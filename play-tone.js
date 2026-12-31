// Plays a sound file once on a fixed output device, whatever the default output is.
// usage: osascript -l JavaScript play-tone.js DEVICE FILE     (DEVICE: part of the name)
//        osascript -l JavaScript play-tone.js --list          (all output devices)
// Exit: 0 played, 2 device not connected, other = error. Never uses another device.
ObjC.import('Foundation'); ObjC.import('AppKit'); ObjC.import('CoreAudio'); ObjC.import('stdlib');

// Plain buffers instead of CoreAudio structs: passing the struct crashes osascript.
ObjC.bindFunction('AudioObjectGetPropertyDataSize', ['int', ['uint32', 'void *', 'uint32', 'void *', 'void *']]);
ObjC.bindFunction('AudioObjectGetPropertyData', ['int', ['uint32', 'void *', 'uint32', 'void *', 'void *', 'void *']]);

const SYSTEM_OBJECT = 1, LATIN1 = 5;
const bytesOf = codes => $(String.fromCharCode(...codes)).dataUsingEncoding(LATIN1).mutableCopy;
const le32 = n => [n & 255, (n >>> 8) & 255, (n >>> 16) & 255, (n >>> 24) & 255];
const fourcc = s => [...s].reverse().map(c => c.charCodeAt(0));
const address = (sel, scope) => bytesOf([...fourcc(sel), ...fourcc(scope), 0, 0, 0, 0]);

function uint32s(data, size) {
  const s = ObjC.unwrap($.NSString.alloc.initWithDataEncoding(data, LATIN1)), out = [];
  for (let i = 0; i + 3 < size; i += 4)
    out.push((s.charCodeAt(i) | s.charCodeAt(i+1) << 8 | s.charCodeAt(i+2) << 16 | s.charCodeAt(i+3) << 24) >>> 0);
  return out;
}

function ids(obj, sel, scope) {
  const a = address(sel, scope), sz = bytesOf([0, 0, 0, 0]);
  if ($.AudioObjectGetPropertyDataSize(obj, a.mutableBytes, 0, null, sz.mutableBytes) !== 0) return [];
  const n = uint32s(sz, 4)[0];
  if (!n) return [];
  const buf = $.NSMutableData.dataWithLength(n);
  if ($.AudioObjectGetPropertyData(obj, a.mutableBytes, 0, null, sz.mutableBytes, buf.mutableBytes) !== 0) return [];
  return uint32s(buf, uint32s(sz, 4)[0]);
}

function str(obj, sel) {
  const a = address(sel, 'glob'), sz = bytesOf(le32(8)), r = Ref('id');
  if ($.AudioObjectGetPropertyData(obj, a.mutableBytes, 0, null, sz.mutableBytes, r) !== 0) return '';
  return ObjC.unwrap(r[0]) || '';
}

// devices with output channels
const outputs = () => ids(SYSTEM_OBJECT, 'dev#', 'glob')
  .filter(d => ids(d, 'stm#', 'outp').length > 0)
  .map(d => ({ name: str(d, 'lnam'), uid: str(d, 'uid ') }));

function die(code, msg) {
  $.NSFileHandle.fileHandleWithStandardError.writeData($(msg + '\n').dataUsingEncoding(4));
  $.exit(code);
}

function run(argv) {
  if (argv[0] === '--list') return outputs().map(d => d.name + ' | ' + d.uid).join('\n');
  if (argv.length !== 2 || !argv[0]) die(64, 'usage: play-tone.js DEVICE FILE');
  const dev = outputs().find(d => d.name.includes(argv[0]));
  if (!dev) die(2, 'output device not found: ' + argv[0]);
  const snd = $.NSSound.alloc.initWithContentsOfFileByReference($(argv[1]), true);
  if (snd.isNil()) die(3, 'cannot read sound: ' + argv[1]);
  snd.setPlaybackDeviceIdentifier($(dev.uid));
  if (ObjC.unwrap(snd.playbackDeviceIdentifier) !== dev.uid) die(4, 'device not accepted: ' + dev.uid);
  if (!snd.play) die(5, 'play failed');
  // the limit ends a playback that hangs, e.g. after sleep or unplugging
  const limit = Date.now() + (snd.duration + 5) * 1000;
  while (snd.playing && Date.now() < limit)
    $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.25));
  $.exit(0);
}
