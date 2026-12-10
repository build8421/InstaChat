# InstaChat - Anti-Doomscrolling Direct Messenger

An intentional, distraction-free iOS app built with SwiftUI that gives you access exclusively to Instagram Direct Messages. It strips away the algorithm feeds, reels, stories, explore tab, and all doomscrolling mechanics so you can stay connected with friends without wasting hours scrolling.


## Problem and Solution

- The Problem: Having Instagram installed on your phone just to stay in touch with friends or family leads to mindless scrolling through Reels, Explore, and Stories.
- The Solution: A locked-down, native iOS WebKit container that opens directly to Instagram Direct Inbox (/direct/inbox/), injects custom CSS/JS to strip away all distracting feeds and banners, and strictly blocks navigation to feeds or reels.


## How It Works (Screenshots)

<table>
  <tr>
    <td align="center">
      <img src="screenshots/login-screen.png" alt="InstaChat Instagram Login Screen" width="240" /><br />
      <strong>1. Instagram Login</strong><br />
      <sub>Authenticates directly via Instagram's login flow with floating reload and settings controls.</sub>
    </td>
    <td align="center">
      <img src="screenshots/direct-inbox.png" alt="InstaChat Distraction-Free Direct Inbox" width="240" /><br />
      <strong>2. Direct Messages Only</strong><br />
      <sub>Opens straight into your Direct Inbox with feeds, Reels, Explore, and bottom navigation stripped away.</sub>
    </td>
  </tr>
</table>


## Architecture and How It Works

1. Direct Inbox by Default
   - Opens straight to https://www.instagram.com/direct/inbox/ or the login screen.
   - Full access to all direct chats, message requests, voice messages, and media sharing.
   - Native iOS swipe-to-back gestures allow natural navigation between conversations and the inbox.

2. Persistent Session (WKWebsiteDataStore)
   - Uses persistent cookie storage via WKWebsiteDataStore.default().
   - Log in once and stay authenticated across app launches.

3. DOM and CSS Stripping (DistractionFreeScripts.swift)
   - Automatically removes bottom navigation bar (Home, Explore, Reels, Profile tabs).
   - Removes top header explore and notification triggers.
   - Removes app upsell banners ("Use the App", "Get Instagram", etc.).
   - Auto-dismisses "Turn on notifications" and "Save password" modals.
   - Authentication pages (/accounts/login/) render untouched so login and 2FA work reliably.

4. Navigation Policy Guard (WKNavigationDelegate + SPA Route Guard)
   - Allowed: Direct inbox (/direct/inbox/), conversation threads (/direct/t/*), message requests, login (/accounts/*, 2FA, OAuth, Meta Accounts Center), and media CDNs.
   - Blocked: Home feed (/), Reels (/reels/), and Explore (/explore/). If Instagram attempts to route to feeds or reels (via full navigation or client-side SPA history transitions), InstaChat immediately redirects back to Direct Inbox.
   - External Web Links: Safe links tapped inside direct messages open externally in Mobile Safari.


## File Structure

- MyApp.swift: App lifecycle entry point.
- ContentView.swift: Main view container with minimalist floating controls (reload, settings, and loading indicator).
- InstagramWebView.swift: Native UIViewRepresentable wrapping WKWebView and enforcing navigation/SPA lockdown.
- DistractionFreeScripts.swift: Injected CSS and JavaScript rules that strip distracting UI elements and enforce Direct-only SPA routing.
- SettingsView.swift: Settings sheet to log out or clear stored session data.
- DirectChatConfig.swift: Core URL routing constants and distraction-route checks for Direct Inbox.
