/**
 * Unified P2P Bridge for Huawei Watch GT 5 (Wear Engine + HuaSideload-compatible JS API).
 * Wraps Huawei's vendored `wearengine.js` (`@system.wearengine`) cleanly so the UI page
 * never couples directly to low-level SDK callbacks.
 */
import { P2pClient, Message, Builder } from '../wearengine/wearengine.js';
import { PHONE_APP_PACKAGE_NAME, PHONE_APP_FINGERPRINT } from './constants.js';
import { buildCommandJson, parseNavPayload } from './navUtils.js';

function Bridge() {
  this.p2p = null;
  this.registered = false;
  this.onMessageCb = null;
  this.onFileCb = null;
  this.onStatusCb = null;
}

Bridge.prototype.init = function (callbacks) {
  this.onMessageCb = callbacks && callbacks.onMessage ? callbacks.onMessage : null;
  this.onFileCb = callbacks && callbacks.onFile ? callbacks.onFile : null;
  this.onStatusCb = callbacks && callbacks.onStatus ? callbacks.onStatus : null;

  try {
    this.p2p = new P2pClient();
    this.p2p.setPeerPkgName(PHONE_APP_PACKAGE_NAME);
    this.p2p.setPeerFingerPrint(PHONE_APP_FINGERPRINT);
  } catch (err) {
    console.error('[GT5Nav Bridge] Init failed: ' + (err && err.message ? err.message : err));
    if (this.onStatusCb) this.onStatusCb('sdk_unavailable');
    return false;
  }

  this.registerReceiver();
  return true;
};

Bridge.prototype.registerReceiver = function () {
  if (!this.p2p) return;
  const self = this;

  try {
    this.p2p.registerReceiver({
      onSuccess: function () {
        self.registered = true;
        console.info('[GT5Nav Bridge] Receiver registered');
        if (self.onStatusCb) self.onStatusCb('registered');
      },
      onFailure: function () {
        self.registered = false;
        console.error('[GT5Nav Bridge] Receiver registration failed');
        if (self.onStatusCb) self.onStatusCb('register_failed');
      },
      onReceiveMessage: function (data) {
        if (!data) return;
        if (data.isFileType) {
          console.info('[GT5Nav Bridge] File received: ' + data.name);
          if (self.onFileCb) self.onFileCb(data.name);
        } else {
          const parsed = parseNavPayload(data);
          if (parsed && self.onMessageCb) {
            self.onMessageCb(parsed);
          }
        }
      }
    });
  } catch (err) {
    console.error('[GT5Nav Bridge] registerReceiver error: ' + err);
  }
};

Bridge.prototype.pingPhone = function (cb) {
  if (!this.p2p) {
    if (cb) cb(false);
    return;
  }
  try {
    this.p2p.ping({
      onSuccess: function () {
        if (cb) cb(true);
      },
      onFailure: function () {
        if (cb) cb(false);
      },
      onPingResult: function (res) {
        console.info('[GT5Nav Bridge] Ping result: ' + JSON.stringify(res));
      }
    });
  } catch (err) {
    if (cb) cb(false);
  }
};

Bridge.prototype.sendCommand = function (cmd, extra, cb) {
  if (!this.p2p) {
    if (cb) cb(false);
    return;
  }
  const text = buildCommandJson(cmd, extra);
  try {
    const builder = new Builder();
    builder.setDescription(text);
    const msg = new Message();
    msg.builder = builder;

    this.p2p.send(msg, {
      onSuccess: function () {
        if (cb) cb(true);
      },
      onFailure: function () {
        if (cb) cb(false);
      },
      onSendResult: function (res) {
        if (res && res.code !== 207) {
          console.warn('[GT5Nav Bridge] Send code: ' + res.code);
        }
      },
      onSendProgress: function () {}
    });
  } catch (err) {
    console.error('[GT5Nav Bridge] sendCommand error: ' + err);
    if (cb) cb(false);
  }
};

Bridge.prototype.dispose = function () {
  if (!this.p2p || !this.registered) return;
  try {
    this.p2p.unregisterReceiver({
      onSuccess: function () {
        console.info('[GT5Nav Bridge] Receiver unregistered');
      }
    });
  } catch (err) {}
  this.registered = false;
};

const bridge = new Bridge();
export default bridge;
