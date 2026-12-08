/**
 * MASHWAR (مشوار) In-App WebRTC Voice Engine & Audio Tones Bridge
 * Zero-dependency browser WebRTC + Web Audio API ringtone/ringback engine.
 */
(function () {
  'use strict';

  const DEFAULT_ICE_SERVERS = [
    { urls: 'stun:stun.l.google.com:19302' },
    { urls: 'stun:stun1.l.google.com:19302' },
    { urls: 'stun:stun2.l.google.com:19302' },
    { urls: 'stun:stun3.l.google.com:19302' },
    { urls: 'stun:stun4.l.google.com:19302' },
    { urls: 'stun:stun.cloudflare.com:3478' },
    {
      urls: 'turn:openrelay.metered.ca:80',
      username: 'openrelayproject',
      credential: 'openrelayproject',
    },
    {
      urls: 'turn:openrelay.metered.ca:80?transport=tcp',
      username: 'openrelayproject',
      credential: 'openrelayproject',
    },
    {
      urls: 'turn:openrelay.metered.ca:443',
      username: 'openrelayproject',
      credential: 'openrelayproject',
    },
    {
      urls: 'turn:openrelay.metered.ca:443?transport=tcp',
      username: 'openrelayproject',
      credential: 'openrelayproject',
    },
    {
      urls: 'turns:openrelay.metered.ca:443?transport=tcp',
      username: 'openrelayproject',
      credential: 'openrelayproject',
    },
  ];

  let customIceServers = [];

  function sanitizeIceServerList(servers) {
    if (!Array.isArray(servers)) return [];
    const result = [];
    for (let i = 0; i < servers.length; i++) {
      const entry = servers[i];
      if (!entry || typeof entry !== 'object') continue;
      let urls = null;
      if (typeof entry.urls === 'string' && entry.urls.trim()) {
        urls = entry.urls.trim();
      } else if (Array.isArray(entry.urls)) {
        const cleaned = entry.urls
          .filter(function (u) {
            return typeof u === 'string' && u.trim().length > 0;
          })
          .map(function (u) {
            return u.trim();
          });
        if (cleaned.length > 0) urls = cleaned;
      }
      if (!urls) continue;
      const sanitized = { urls: urls };
      if (typeof entry.username === 'string' && entry.username.length > 0) {
        sanitized.username = entry.username;
      }
      if (typeof entry.credential === 'string' && entry.credential.length > 0) {
        sanitized.credential = entry.credential;
      }
      if (
        typeof entry.credentialType === 'string' &&
        entry.credentialType.trim().length > 0
      ) {
        sanitized.credentialType = entry.credentialType.trim();
      }
      result.push(sanitized);
    }
    return result;
  }

  function getActiveIceServers() {
    const runtimeTurnServers = sanitizeIceServerList(window.MASHWAR_TURN_CONFIG);
    const merged = [];
    const seen = new Set();

    function appendUnique(list) {
      for (let i = 0; i < list.length; i++) {
        const item = list[i];
        const key = JSON.stringify({
          urls: item.urls,
          username: item.username || '',
          credential: item.credential || '',
        });
        if (!seen.has(key)) {
          seen.add(key);
          merged.push(
            Object.assign(
              {},
              item,
              Array.isArray(item.urls) ? { urls: item.urls.slice() } : null
            )
          );
        }
      }
    }

    appendUnique(runtimeTurnServers);
    appendUnique(customIceServers);
    appendUnique(DEFAULT_ICE_SERVERS);
    return merged;
  }

  let pc = null;
  let localStream = null;
  let remoteAudioEl = null;
  let isMuted = false;
  let speakerEnabled = true;
  let pendingIceCandidates = [];
  let iceRestartAttempted = false;
  let pendingUnlockGestureHandler = null;

  // Web Audio API tone generator state
  let audioCtx = null;
  let toneInterval = null;
  let activeOscillators = [];

  // Voice activity level analyser (shares single audioCtx to avoid iOS WebKit audio silence)
  let analyserSource = null;
  let analyserNode = null;
  let analyserInterval = null;

  function ensureAudioContext() {
    try {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (!AudioCtx) return null;
      if (!audioCtx || audioCtx.state === 'closed') {
        audioCtx = new AudioCtx();
      }
      if (audioCtx.state === 'suspended') {
        audioCtx.resume().catch(function () {});
      }
      return audioCtx;
    } catch (_) {
      return null;
    }
  }

  function playToneBurst(freqs, durationMs, gainLevel) {
    const ctx = ensureAudioContext();
    if (!ctx) return;
    try {
      const now = ctx.currentTime;
      const masterGain = ctx.createGain();
      masterGain.gain.setValueAtTime(0.0001, now);
      masterGain.gain.exponentialRampToValueAtTime(gainLevel || 0.08, now + 0.03);
      masterGain.gain.exponentialRampToValueAtTime(
        0.0001,
        now + durationMs / 1000
      );
      masterGain.connect(ctx.destination);

      freqs.forEach(function (f) {
        const osc = ctx.createOscillator();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(f, now);
        osc.connect(masterGain);
        osc.start(now);
        osc.stop(now + durationMs / 1000 + 0.02);
        activeOscillators.push(osc);
      });
    } catch (_) {}
  }

  function stopTones() {
    if (toneInterval) {
      clearInterval(toneInterval);
      toneInterval = null;
    }
    activeOscillators.forEach(function (osc) {
      try {
        osc.stop();
      } catch (_) {}
    });
    activeOscillators = [];
  }

  function startRingbackTone() {
    stopTones();
    // Classic soft Gulf/European ringback: 425 Hz, 1.0s on, 2.5s off
    playToneBurst([425, 440], 950, 0.055);
    toneInterval = setInterval(function () {
      playToneBurst([425, 440], 950, 0.055);
    }, 3200);
  }

  function startIncomingRingtone() {
    stopTones();
    // Pleasant modern dual-chime incoming ringtone
    function pulse() {
      playToneBurst([523.25, 659.25], 280, 0.09);
      setTimeout(function () {
        if (toneInterval) {
          playToneBurst([659.25, 783.99], 320, 0.09);
        }
      }, 320);
    }
    pulse();
    toneInterval = setInterval(pulse, 2200);
  }

  function playConnectTone() {
    stopTones();
    playToneBurst([587.33, 880.0], 180, 0.07);
  }

  function playEndTone() {
    stopTones();
    playToneBurst([440, 329.63], 240, 0.07);
  }

  function ensureRemoteAudioElement() {
    if (!remoteAudioEl) {
      remoteAudioEl = document.getElementById('mashwar-remote-audio');
    }
    if (!remoteAudioEl) {
      remoteAudioEl = document.createElement('audio');
      remoteAudioEl.id = 'mashwar-remote-audio';
      remoteAudioEl.style.display = 'none';
    }
    remoteAudioEl.autoplay = true;
    remoteAudioEl.playsInline = true;
    remoteAudioEl.setAttribute('playsinline', 'true');
    remoteAudioEl.setAttribute('webkit-playsinline', 'true');
    remoteAudioEl.muted = false;
    remoteAudioEl.volume = speakerEnabled ? 1.0 : 0.45;
    if (!remoteAudioEl.parentNode && document.body) {
      document.body.appendChild(remoteAudioEl);
    }
    return remoteAudioEl;
  }

  function detachAudioUnlockGestureListener() {
    if (!pendingUnlockGestureHandler) return;
    try {
      window.removeEventListener('pointerdown', pendingUnlockGestureHandler);
      window.removeEventListener('touchstart', pendingUnlockGestureHandler);
    } catch (_) {}
    pendingUnlockGestureHandler = null;
  }

  function unlockAudio() {
    const ctx = ensureAudioContext();
    if (ctx) {
      try {
        if (ctx.state === 'suspended') {
          ctx.resume().catch(function () {});
        }
        const buffer = ctx.createBuffer(1, 1, 22050);
        const source = ctx.createBufferSource();
        source.buffer = buffer;
        source.connect(ctx.destination);
        source.start(0);
      } catch (_) {}
    }
    try {
      const audioEl = ensureRemoteAudioElement();
      audioEl.muted = false;
      audioEl.volume = speakerEnabled ? 1.0 : 0.45;
      const playPromise = audioEl.play();
      if (playPromise && typeof playPromise.catch === 'function') {
        playPromise.catch(function () {});
      }
    } catch (_) {}
  }

  function attachAudioUnlockOnNextGesture() {
    if (pendingUnlockGestureHandler) return;
    pendingUnlockGestureHandler = function () {
      detachAudioUnlockGestureListener();
      unlockAudio();
      if (remoteAudioEl && remoteAudioEl.srcObject) {
        try {
          remoteAudioEl.muted = false;
          remoteAudioEl.volume = speakerEnabled ? 1.0 : 0.45;
          remoteAudioEl.play().catch(function () {});
        } catch (_) {}
      }
    };
    try {
      window.addEventListener('pointerdown', pendingUnlockGestureHandler, {
        once: true,
        passive: true,
      });
      window.addEventListener('touchstart', pendingUnlockGestureHandler, {
        once: true,
        passive: true,
      });
    } catch (_) {}
  }

  function stopAnalyser() {
    if (analyserInterval) {
      clearInterval(analyserInterval);
      analyserInterval = null;
    }
    if (analyserSource) {
      try {
        analyserSource.disconnect();
      } catch (_) {}
      analyserSource = null;
    }
    if (analyserNode) {
      try {
        analyserNode.disconnect();
      } catch (_) {}
      analyserNode = null;
    }
  }

  function startAudioLevelMonitor(stream, onAudioLevel) {
    stopAnalyser();
    if (!stream || typeof onAudioLevel !== 'function') return;
    try {
      const ctx = ensureAudioContext();
      if (!ctx) return;
      analyserSource = ctx.createMediaStreamSource(stream);
      analyserNode = ctx.createAnalyser();
      analyserNode.fftSize = 256;
      analyserSource.connect(analyserNode);
      const data = new Uint8Array(analyserNode.frequencyBinCount);
      analyserInterval = setInterval(function () {
        if (isMuted || !analyserNode) {
          onAudioLevel(0.0);
          return;
        }
        analyserNode.getByteFrequencyData(data);
        let sum = 0;
        for (let i = 0; i < data.length; i++) {
          sum += data[i];
        }
        const avg = sum / data.length;
        const normalized = Math.min(1.0, avg / 70.0);
        onAudioLevel(normalized);
      }, 140);
    } catch (_) {}
  }

  async function acquireMicrophone() {
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      return { stream: null, granted: false, warning: 'media_devices_unavailable' };
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: {
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
        },
        video: false,
      });
      return { stream: stream, granted: true, warning: '' };
    } catch (err) {
      return {
        stream: null,
        granted: false,
        warning: (err && err.name) ? String(err.name) : 'mic_denied',
      };
    }
  }

  async function flushPendingIceCandidates() {
    if (!pc || !pc.remoteDescription || !pc.remoteDescription.type) return;
    if (pendingIceCandidates.length === 0) return;
    const queued = pendingIceCandidates.splice(0, pendingIceCandidates.length);
    for (let i = 0; i < queued.length; i++) {
      if (!pc) break;
      try {
        await pc.addIceCandidate(new RTCIceCandidate(queued[i]));
      } catch (_) {}
    }
  }

  function cleanupPeer() {
    stopAnalyser();
    detachAudioUnlockGestureListener();
    pendingIceCandidates = [];
    iceRestartAttempted = false;
    if (pc) {
      try {
        pc.onicecandidate = null;
        pc.ontrack = null;
        pc.onconnectionstatechange = null;
        pc.oniceconnectionstatechange = null;
        pc.close();
      } catch (_) {}
      pc = null;
    }
    if (localStream) {
      try {
        localStream.getTracks().forEach(function (t) {
          t.stop();
        });
      } catch (_) {}
      localStream = null;
    }
    if (remoteAudioEl) {
      try {
        remoteAudioEl.pause();
        remoteAudioEl.srcObject = null;
      } catch (_) {}
    }
    isMuted = false;
  }

  function createPeerConnection(onIceCandidate, onConnectionState) {
    cleanupPeer();
    pc = new RTCPeerConnection({
      iceServers: getActiveIceServers(),
      iceCandidatePoolSize: 10,
    });

    pc.onicecandidate = function (event) {
      if (event.candidate && typeof onIceCandidate === 'function') {
        try {
          onIceCandidate(
            JSON.stringify({
              candidate: event.candidate.candidate || '',
              sdpMid: event.candidate.sdpMid || null,
              sdpMLineIndex:
                typeof event.candidate.sdpMLineIndex === 'number'
                  ? event.candidate.sdpMLineIndex
                  : null,
            })
          );
        } catch (_) {}
      }
    };

    pc.ontrack = function (event) {
      const audioEl = ensureRemoteAudioElement();
      if (event.streams && event.streams[0]) {
        audioEl.srcObject = event.streams[0];
      } else {
        const ms = new MediaStream();
        ms.addTrack(event.track);
        audioEl.srcObject = ms;
      }
      audioEl.muted = false;
      audioEl.volume = speakerEnabled ? 1.0 : 0.45;
      try {
        const playPromise = audioEl.play();
        if (playPromise && typeof playPromise.catch === 'function') {
          playPromise.catch(function () {
            attachAudioUnlockOnNextGesture();
          });
        }
      } catch (_) {
        attachAudioUnlockOnNextGesture();
      }
    };

    const notifyState = function () {
      if (!pc || typeof onConnectionState !== 'function') return;
      const state = pc.connectionState || pc.iceConnectionState || 'new';
      onConnectionState(String(state));
    };

    pc.onconnectionstatechange = notifyState;
    pc.oniceconnectionstatechange = function () {
      if (
        pc &&
        pc.iceConnectionState === 'failed' &&
        !iceRestartAttempted &&
        typeof pc.restartIce === 'function'
      ) {
        iceRestartAttempted = true;
        try {
          pc.restartIce();
        } catch (_) {}
      }
      notifyState();
    };

    return pc;
  }

  window.MashwarVoice = {
    isSupported: function () {
      return typeof window.RTCPeerConnection !== 'undefined';
    },

    configureIceServers: function (servers) {
      customIceServers = sanitizeIceServerList(servers);
      return getActiveIceServers();
    },

    getIceServers: function () {
      return getActiveIceServers();
    },

    createOffer: async function (onIceCandidate, onConnectionState, onAudioLevel) {
      const peer = createPeerConnection(onIceCandidate, onConnectionState);
      unlockAudio();
      const mic = await acquireMicrophone();
      localStream = mic.stream;
      if (localStream) {
        localStream.getTracks().forEach(function (track) {
          track.enabled = !isMuted;
          peer.addTrack(track, localStream);
        });
        startAudioLevelMonitor(localStream, onAudioLevel);
      } else {
        // Still negotiate receive-only audio so user can hear the other party
        peer.addTransceiver('audio', { direction: 'recvonly' });
      }

      const offer = await peer.createOffer({
        offerToReceiveAudio: true,
        offerToReceiveVideo: false,
      });
      await peer.setLocalDescription(offer);

      return JSON.stringify({
        sdp: offer.sdp || '',
        type: offer.type || 'offer',
        micGranted: mic.granted,
        warning: mic.warning || '',
      });
    },

    acceptOffer: async function (
      offerSdp,
      offerType,
      onIceCandidate,
      onConnectionState,
      onAudioLevel
    ) {
      const peer = createPeerConnection(onIceCandidate, onConnectionState);
      unlockAudio();
      const mic = await acquireMicrophone();
      localStream = mic.stream;
      if (localStream) {
        localStream.getTracks().forEach(function (track) {
          track.enabled = !isMuted;
          peer.addTrack(track, localStream);
        });
        startAudioLevelMonitor(localStream, onAudioLevel);
      } else {
        peer.addTransceiver('audio', { direction: 'recvonly' });
      }

      await peer.setRemoteDescription(
        new RTCSessionDescription({
          sdp: offerSdp,
          type: offerType || 'offer',
        })
      );
      await flushPendingIceCandidates();

      const answer = await peer.createAnswer();
      await peer.setLocalDescription(answer);

      return JSON.stringify({
        sdp: answer.sdp || '',
        type: answer.type || 'answer',
        micGranted: mic.granted,
        warning: mic.warning || '',
      });
    },

    setRemoteAnswer: async function (answerSdp, answerType) {
      if (!pc) return;
      if (pc.currentRemoteDescription) return;
      await pc.setRemoteDescription(
        new RTCSessionDescription({
          sdp: answerSdp,
          type: answerType || 'answer',
        })
      );
      await flushPendingIceCandidates();
    },

    addIceCandidate: async function (candidateJson) {
      if (!pc || !candidateJson) return;
      try {
        const parsed = JSON.parse(candidateJson);
        if (!parsed || !parsed.candidate) return;
        if (!pc.remoteDescription || !pc.remoteDescription.type) {
          pendingIceCandidates.push(parsed);
          return;
        }
        await pc.addIceCandidate(new RTCIceCandidate(parsed));
      } catch (_) {}
    },

    setMuted: function (muted) {
      unlockAudio();
      isMuted = Boolean(muted);
      if (localStream) {
        localStream.getAudioTracks().forEach(function (t) {
          t.enabled = !isMuted;
        });
      }
      return isMuted;
    },

    setSpeaker: function (enabled) {
      speakerEnabled = Boolean(enabled);
      unlockAudio();
      if (remoteAudioEl) {
        remoteAudioEl.muted = false;
        remoteAudioEl.volume = speakerEnabled ? 1.0 : 0.45;
      }
      return speakerEnabled;
    },

    unlockAudio: unlockAudio,

    startRingbackTone: startRingbackTone,
    startIncomingRingtone: startIncomingRingtone,
    stopTones: stopTones,
    playConnectTone: playConnectTone,
    playEndTone: playEndTone,

    hangup: function () {
      stopTones();
      cleanupPeer();
    },
  };
})();
