// Prints what is playing, as a line of JSON, each time it changes. macOS only tells its own programs, and osascript is one.
// The app starts it and reads the lines. It stops by itself when the app is gone.
ObjC.import('Foundation'); ObjC.import('unistd')
function run() {
  $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load
  const Request = $.NSClassFromString('MRNowPlayingRequest'), parent = $.getppid()
  const out = $.NSFileHandle.fileHandleWithStandardOutput
  let last = ''
  while ($.getppid() === parent) {
    let line = '{}'
    try {
      const item = Request.localNowPlayingItem, path = Request.localNowPlayingPlayerPath
      if (item && !item.isNil()) {
        const info = item.nowPlayingInfo
        const get = (k) => { const v = info.valueForKey('kMRMediaRemoteNowPlayingInfo' + k); return v && !v.isNil() ? v : null }
        const text = (k) => { const v = get(k); return v ? String(ObjC.unwrap(v)) : '' }, number = (k) => { const v = get(k); return v ? Number(ObjC.unwrap(v)) : 0 }
        const stamp = get('Timestamp')
        const app = path && !path.isNil() && !path.client.isNil() ? path.client : null
        const parent = app && !app.parentApplicationBundleIdentifier.isNil() ? ObjC.unwrap(app.parentApplicationBundleIdentifier) : ''
        line = JSON.stringify({ title: text('Title'), artist: text('Artist'), album: text('Album'), app: parent || (app ? ObjC.unwrap(app.bundleIdentifier) : ''), rate: number('PlaybackRate'), duration: number('Duration'), elapsed: number('ElapsedTime'), stamp: stamp ? stamp.timeIntervalSince1970 : 0 })
      }
    } catch (e) { line = '{}' }
    if (line !== last) { last = line; out.writeData($(line + '\n').dataUsingEncoding($.NSUTF8StringEncoding)) }
    $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(1))
  }
}
