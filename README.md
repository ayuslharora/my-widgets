<img src="docs/icon.png" width="96" alt="">

# My Widgets

Twenty-one glassy widgets for the Mac's desktop and Notification Center, with animations that never stop.

**[Play with them at widget.ayuslh.in](https://widget.ayuslh.in)**, and [vote for your favourite](https://github.com/ayuslharora/my-widgets/issues/1).

<p align="center">
  <picture><img src="docs/playing.webp" width="378" alt="Now Playing"></picture> <picture><img src="docs/orbital.webp" width="180" alt="Orbital"></picture> <picture><img src="docs/weather.webp" width="180" alt="Weather"></picture><br>
  <picture><img src="docs/battery.webp" width="180" alt="Battery"></picture> <picture><img src="docs/clock.webp" width="180" alt="Clock"></picture> <picture><img src="docs/next.webp" width="378" alt="Next Up"></picture><br>
  <picture><img src="docs/claude-today.webp" width="378" alt="Claude Today"></picture> <picture><img src="docs/pomodoro.webp" width="378" alt="Pomodoro"></picture><br>
  <picture><img src="docs/claude-code.webp" width="378" alt="Claude Code"></picture> <picture><img src="docs/month.webp" width="180" alt="Month"></picture> <picture><img src="docs/storage.webp" width="180" alt="Storage"></picture><br>
  <picture><img src="docs/timer.webp" width="378" alt="Timer"></picture> <picture><img src="docs/stopwatch.webp" width="378" alt="Stopwatch"></picture><br>
  <picture><img src="docs/youtube.webp" width="378" alt="Now Playing with a YouTube video"></picture> <picture><img src="docs/today.webp" width="378" alt="Today"></picture><br>
  <picture><img src="docs/screen-time.webp" width="378" alt="Screen Time"></picture> <picture><img src="docs/codex-today.webp" width="378" alt="Codex Today"></picture>
</p>

These are drawn from the widgets' own code, with sample data.

### Try a few here

Click one, as you would tap it on your Mac.

<details>
<summary><b>Break the cookie</b><br><picture><img src="docs/cookie.webp" width="180" alt="Fortune Cookie, closed"></picture></summary>
<br>
<picture><img src="docs/fortune.webp" width="378" alt="Fortune Cookie, open"></picture>
</details>

<details>
<summary><b>See what is using the memory</b><br><picture><img src="docs/system.webp" width="378" alt="System"></picture></summary>
<br>
<picture><img src="docs/memory.webp" width="378" alt="The apps using the most memory"></picture>
</details>

<details>
<summary><b>See the other countdowns</b><br><picture><img src="docs/count-flip.webp" width="378" alt="Countdown as a flip clock"></picture></summary>
<br>
<picture><img src="docs/count-flower.webp" width="180" alt="Countdown as a flower"></picture> <picture><img src="docs/count-number.webp" width="180" alt="Countdown as a number"></picture> <picture><img src="docs/count-beads.webp" width="180" alt="Countdown as beads"></picture> <picture><img src="docs/count-moon.webp" width="180" alt="Countdown as a moon"></picture> <picture><img src="docs/count-tide.webp" width="180" alt="Countdown as a tide"></picture>
</details>

| Widget | What it shows |
|---|---|
| **Today** | How long you're free, and your calendar as a line |
| **Next Up** | A little train on its way to your next event, also from Google Calendar |
| **System** | Processor, graphics and memory as tubes of water, with a thermometer for the chip. Tap a tube to see which apps use the most. macOS updates it every few minutes |
| **Now Playing** | A record that turns while music plays, in its Spotify or Music cover. A YouTube video gets a glowing screen, and the large size lists your other open videos. Play, skip, jump and volume |
| **Battery** | A laptop filled with water: green, yellow, then red. Time left, time to full, and headphone battery |
| **Weather** | The real sky over your city, with the next hours' temperatures as hills |
| **Pomodoro** | A candle burns down while you focus, and a cup of tea empties while you rest |
| **Timer** | An hourglass for 5, 10, 15 or 30 minutes |
| **Stopwatch** | A tree that grows a ring every minute |
| **Clock** | The hour fills with water as its minutes pass |
| **Month** | A bead for each day, on a wire for each week |
| **Countdown** | The days until a date, in six designs: a flower, a flip clock, a big number, a rising tide, beads or a growing moon. Square or long. Pick its colour and icon |
| **Storage** | A brick wall that grows as your Mac fills up |
| **Claude Today** | Your time with [Claude Code](https://claude.com/claude-code), your top projects and your 5-hour limit, with a mascot |
| **Codex Today** | The same for [Codex](https://openai.com/codex), with its own mascot |
| **Claude Code** and **Codex** | Your last two weeks with each as a constellation, and your limit |
| **Screen Time** | A skyline with a lit window for every ten minutes, and your top apps |
| **Orbital** | The planets around the sun, where they really are today |
| **Fortune Cookie** | Tap to break it and read your fortune |
| **Photo** | Photos you choose and crop, taking turns with the animation you pick |

In the app you set the blur, darkness, colour, animations, city, countdown and photos, and see every widget change as you do.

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
- **Now Playing** keeps the app running in the background, without a window, while the widget is on screen. macOS asks
  before it lets the app look for a cover in Spotify, Music or your browser.
- **Weather** and **Countdown** need a city and a date. Choose them in the app.
- The code also has an **Internships** widget. It reads the file of a separate app that isn't public, so it is
  only built on a Mac that has one.

`make readme` draws the pictures above again.

## Privacy

- Everything is read on your Mac and stays there. The weather comes from [Open-Meteo](https://open-meteo.com),
  which gets the city name you search for, then its coordinates. **Now Playing** gets covers from
  Spotify, and pictures of the videos in your open tabs from YouTube. For music in a browser, it looks the cover up in
  Apple's public catalogue by song, artist and album.
- **Claude Today** and the **Codex** widgets use only times, folders and limits from the logs, never your messages.
- **Photo** keeps its own copies in `~/Library/Application Support/MyWidgets`. Your originals aren't changed.

## Good to know

macOS has no official way to keep a widget moving or fully see-through. This app uses two WidgetKit features that
Apple doesn't document, so a macOS update could break them, and it can't go on the App Store. The animations also
use some power while the widgets are on screen. You can turn them off in the app.

This is a personal project. It isn't made or endorsed by Anthropic or OpenAI; the mascots are pixel drawings of theirs.

## License

[MIT](LICENSE)
