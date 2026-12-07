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

  // Web Audio API tone generator state
  let audioCtx = null;
  let toneInterval = null;
  let activeOscillators = [];

  // Voice activity level analyser
  let analyserCtx = null;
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
      remoteAudioEl.autoplay = true;
      remoteAudioEl.playsInline = true;
      remoteAudioEl.style.display = 'none';
      document.body.appendChild(remoteAudioEl);
    }
    remoteAudioEl.volume = speakerEnabled ? 1.0 : 0.45;
    return remoteAudioEl;
  }

  function stopAnalyser() {
    if (analyserInterval) {
      clearInterval(analyserInterval);
      analyserInterval = null;
    }
    if (analyserCtx) {
      try {
        analyserCtx.close();
      } catch (_) {}
      analyserCtx = null;
    }
  }

  function startAudioLevelMonitor(stream, onAudioLevel) {
    stopAnalyser();
    if (!stream || typeof onAudioLevel !== 'function') return;
    try {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (!AudioCtx) return;
      analyserCtx = new AudioCtx();
      const source = analyserCtx.createMediaStreamSource(stream);
      const analyser = analyserCtx.createAnalyser();
      analyser.fftSize = 256;
      source.connect(analyser);
      const data = new Uint8Array(analyser.frequencyBinCount);
      analyserInterval = setInterval(function () {
        if (isMuted) {
          onAudioLevel(0.0);
          return;
        }
        analyser.getByteFrequencyData(data);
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

  function cleanupPeer() {
    stopAnalyser();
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
    pc = new RTCPeerConnection({ iceServers: getActiveIceServers() });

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
      audioEl.play().catch(function () {});
    };

    const notifyState = function () {
      if (!pc || typeof onConnectionState !== 'function') return;
      const state = pc.connectionState || pc.iceConnectionState || 'new';
      onConnectionState(String(state));
    };

    pc.onconnectionstatechange = notifyState;
    pc.oniceconnectionstatechange = notifyState;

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
    },

    addIceCandidate: async function (candidateJson) {
      if (!pc || !candidateJson) return;
      try {
        const parsed = JSON.parse(candidateJson);
        if (!parsed || !parsed.candidate) return;
        await pc.addIceCandidate(new RTCIceCandidate(parsed));
      } catch (_) {}
    },

    setMuted: function (muted) {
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
      if (remoteAudioEl) {
        remoteAudioEl.volume = speakerEnabled ? 1.0 : 0.45;
      }
      return speakerEnabled;
    },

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
