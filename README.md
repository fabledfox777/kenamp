# KenAMP native shell

A tiny iPhone app that wraps the KenAMP web player in a real app shell.
Stage 1 of the native KenAMP plan: the app is one full-screen web view
pointing at your existing KenAMP page, with the audio background mode and
a playback audio session declared, so iOS treats it as a music player app
instead of a random Safari page. That is what gives the lock screen
player a true app to open, and it is the test for whether AirPods
play/pause and long pauses behave better than the home screen web app.

The KenAMP web app itself does not change. This shell just opens it.

Nothing personal is in this code. No server address, no password, no
account details. The app asks for your KenAMP address the first time it
runs and keeps it on the phone only, so this repo is safe to keep public.

## What you need

- A GitHub account (free). GitHub builds the app; no Mac is needed.
- Your iPhone, a Windows PC, and a cable for the one-time SideStore setup.
- Your free Apple ID. SideStore signs the app with it during install.

## Step 1: build the app on GitHub

1. Put this project in a new GitHub repository. Public is fine and keeps
   the build minutes free; the code has nothing private in it.
2. Open the repo on GitHub, go to the **Actions** tab, and pick
   **Build unsigned IPA**.
3. Click **Run workflow**. The build takes a few minutes on GitHub's
   Mac runner.
4. When it finishes, open the run and download the artifact named
   **KenAMP-unsigned-ipa**. Inside is `KenAMP-unsigned.ipa`.
5. Copy the .ipa file to the Windows PC (for the cable setup) or straight
   to the iPhone's Files app (if SideStore is already set up).

The .ipa is unsigned on purpose. SideStore signs it with your Apple ID
when it installs, so no certificates or Apple developer account are
involved anywhere.

## Step 2: one-time SideStore setup (PC and cable)

You only do this once. SideStore is the app that installs other apps on
your phone and keeps them signed.

1. On the iPhone, install **LocalDevVPN** from the App Store. Open it and
   tap **Connect**, and allow the VPN when asked. SideStore needs this
   running whenever it installs or refreshes an app. It only talks to the
   phone itself.
2. On the iPhone, turn on Developer Mode: **Settings, Privacy and
   Security, Developer Mode**. The phone restarts.
3. On the PC, install **iloader** (and iTunes or the Apple Devices app
   if iloader asks for it). Connect the iPhone with a cable and tap
   **Trust** on the phone.
4. In iloader, sign in with your Apple ID, pick your iPhone, and install
   **SideStore**.
5. On the iPhone, open **Settings, General, VPN and Device Management**,
   tap your Apple ID, and trust it.
6. Connect LocalDevVPN, open SideStore, and sign in with the same Apple
   ID. In **My Apps**, tap the **7 DAYS** counter next to SideStore to
   refresh it once. SideStore may close and reopen; that is normal.

If SideStore sign-in fails with error **-80045**, that has been common
since late 2026. In SideStore go to **Settings, User Customizations**,
turn off **On-Device Anisette**, let SideStore restart, and sign in
again.

## Step 3: install KenAMP

1. Connect LocalDevVPN on the phone.
2. Open SideStore, go to **My Apps**, tap the **+** at the top, and pick
   the `KenAMP-unsigned.ipa` file.
3. Open KenAMP from the home screen. The first time, it asks for your
   KenAMP address: enter the same address you open in Safari (the LAN
   address at home, or the Tailscale address), including the port.
4. Sign in to KenAMP in the app, play a song, lock the phone, and test:
   tap the lock screen player and press play/pause on the AirPods.

If the page does not load, the app shows a plain retry screen instead of
a white page. Check the PC is on and the phone is on the home network or
Tailscale, then tap Try Again. Change Address on that screen fixes a
typed-wrong address.

## The free Apple ID limits (read this part)

- **7 days.** An app signed with a free Apple ID stops opening after 7
  days unless it is refreshed. To refresh: connect LocalDevVPN, open
  SideStore, and tap the days counter next to the app, or tap Refresh
  All. SideStore can also refresh in the background while the phone is
  on Wi-Fi with LocalDevVPN connected. A Shortcut can automate it.
- **3 apps at once.** A free Apple ID can hold at most 3 sideloaded apps,
  and SideStore itself counts as one. So SideStore plus KenAMP leaves
  room for one more.
- **Missed the 7 days?** If an app will not open at all, its signature
  expired. Refresh it in SideStore if SideStore still opens; if
  SideStore itself expired, redo the cable setup with iloader from
  Step 2, which takes a few minutes and loses nothing.
- A paid Apple developer account (99 dollars a year) removes both
  limits. Not needed for this test.

## If this test works out

Stage 2, only if needed, is a fully native player (real iOS playback
engine behind the same KenAMP look). Stage 1 exists to answer one
question first: does a native shell alone fix the lock screen and
AirPods behavior? If yes, Stage 2 may never be needed.

## Project layout

- `Sources/KenAMP/` the Swift app (four small files) and the icon set.
- `project.yml` the XcodeGen spec. The Xcode project is generated from
  this on the build runner and is never committed.
- `.github/workflows/build.yml` the build: pinned XcodeGen 2.49.1,
  unsigned build, .ipa packaged and uploaded as an artifact.
