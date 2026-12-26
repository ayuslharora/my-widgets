<img src="docs/icon.png" width="96" alt="">

# My Widgets

Seventeen glassy widgets for the Mac's desktop and Notification Center, with animations that never stop.

<img src="docs/widgets.png" width="768" alt="All the widgets, with sample data">

| Widget | What it shows |
|---|---|
| **Today** | How long you're free, and your calendar as a line |
| **Next Up** | A little train on its way to your next event, also from Google Calendar |
| **Battery** | A laptop filled with water: green, yellow, then red. Time left, time to full, and headphone battery |
| **Weather** | The real sky over your city, with the next hours' temperatures as hills |
| **Pomodoro** | A candle burns down while you focus, and a cup of tea empties while you rest |
| **Timer** | An hourglass for 5, 10, 15 or 30 minutes |
| **Stopwatch** | A tree that grows a ring every minute |
| **Clock** | The hour fills with water as its minutes pass |
| **Month** | A bead for each day, on a wire for each week |
| **Countdown** | A slowly turning flower with a petal for each day left |
| **Storage** | A brick wall that grows as your Mac fills up |
| **Claude Today** | Your time with [Claude Code](https://claude.com/claude-code), your top projects and your 5-hour limit, with a mascot |
| **Codex Today** | The same for [Codex](https://openai.com/codex), with its own mascot |
| **Claude Code** and **Codex** | Your last two weeks with each as a constellation, and your limit |
| **Screen Time** | A skyline with a lit window for every ten minutes, and your top apps |
| **Photo** | Photos you choose and crop, taking turns with the animation you pick |

In the app you set the blur, darkness, animations, city, countdown and photos, and see every widget change as you do.

## Install

You need a Mac with **Apple silicon**, **macOS 14 or later** and Apple's Command Line Tools (`xcode-select --install`).
It has only been used on macOS 26.

```sh
git clone https://github.com/ayuslharora/my-widgets.git
cd my-widgets
make install
open ~/Applications/"My Widgets.app"
```

Then click the date in the menu bar, choose **Edit Widgets** and search for **My Widgets**.

- **Screen Time** needs Full Disk Access, **Today** and **Next Up** need Calendar, and headphone battery needs Bluetooth. The
  app's Access section shows what is allowed.
- **Claude Today** gets its limit and extra mascots from
  [Claude Touch Bar](https://github.com/ayuslharora/ClaudeTouchBar). Without it, you still see your time.
- **Google Calendar:** add your Google account in System Settings > Internet Accounts and turn on Calendars.
  macOS does the syncing, and this app never sees your password. With more than one account, choose which to show.
- **Weather** and **Countdown** need a city and a date. Choose them in the app.
- The code also has an **Internships** widget. It reads the file of a separate app that isn't public, so it is
  only built on a Mac that has one.

## Privacy

- Everything is read on your Mac and stays there. The only request goes to [Open-Meteo](https://open-meteo.com)
  for the weather: the city name you search for, then its coordinates.
- **Claude Today** and the **Codex** widgets use only times, folders and limits from the logs, never your messages.
- **Photo** keeps its own copies in `~/Library/Application Support/MyWidgets`. Your originals aren't changed.

## Good to know

macOS has no official way to keep a widget moving or fully see-through. This app uses two WidgetKit features that
Apple doesn't document, so a macOS update could break them, and it can't go on the App Store. The animations also
use some power while the widgets are on screen. You can turn them off in the app.

This is a personal project. It isn't made or endorsed by Anthropic or OpenAI; the mascots are pixel drawings of theirs.

## License

[MIT](LICENSE)
