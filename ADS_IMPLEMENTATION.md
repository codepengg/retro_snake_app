# Google Mobile Ads Implementation

## Overview
Your Retro Snake app now includes Google Mobile Ads with both **banner ads** and **interstitial ads** configured for Android (Google Play Store).

## What Was Added

### 1. Dependencies
- `google_mobile_ads: ^5.1.0` added to `pubspec.yaml`

### 2. New Ad Manager Module
**File:** `lib/ads/ad_manager.dart`
- Centralized ad management class
- Handles initialization, loading, and displaying ads
- Contains your AdMob credentials (hardcoded for now)

### 3. Initialization in Main App
**File:** `lib/main.dart`
- Async initialization of Google Mobile Ads SDK
- Preloads first interstitial ad on app startup for faster display

### 4. Banner Ads on Game Over Screen
**File:** `lib/ui/game_over_screen.dart`
- Banner ad displays at the bottom of the game over screen
- Loads asynchronously and displays once ready
- Properly disposed when screen closes
- Non-intrusive, doesn't interfere with game content

### 5. Interstitial Ads Between Games
**File:** `lib/game/snake_game.dart`
- Shows full-screen interstitial ad after each game ends
- Displays before navigating to game over screen
- Automatically preloads the next ad after one is shown
- Graceful fallback if ad fails to load

### 6. Android Manifest Permission
**File:** `android/app/src/main/AndroidManifest.xml`
- Added `INTERNET` permission required by Google Mobile Ads

## Ad Unit IDs Used
- **App ID:** ca-app-pub-6946399328028291~8342543921
- **Banner Ad Unit ID:** ca-app-pub-6946399328028291/9663364453
- **Interstitial Ad Unit ID:** ca-app-pub-6946399328028291/2619443957

## User Experience Flow

1. **App Starts** → Mobile Ads SDK initializes, first interstitial loads
2. **Game Playing** → Banner ad at bottom of game over screen (not during gameplay)
3. **Game Ends** → Interstitial ad plays before showing game over screen
4. **Game Over Screen** → Banner ad displays at bottom while player reviews score
5. **Play Again** → Interstitial ad plays again between games

## Testing & Deployment

✅ All 30 existing tests pass
✅ No Dart analysis issues
✅ Ready to build and deploy to Google Play Store

## Next Steps for Production

1. **Test Ad IDs:** During development, consider requesting test ad unit IDs from AdMob for testing without counting impressions
   - Test banner: `ca-app-pub-3940256099942544/6300978111`
   - Test interstitial: `ca-app-pub-3940256099942544/1033173712`

2. **Update Ad Unit IDs:** Replace the hardcoded IDs in `lib/ads/ad_manager.dart` with your production IDs once you're ready to go live (or use environment variables)

3. **Monitor Performance:** Check your AdMob dashboard for impression rates, click-through rates, and revenue

4. **Customize Ad Frequency:** Consider adjusting when ads show by modifying:
   - `AdManager.loadInterstitialAd()` — pre-loads ads
   - `_goToGameOver()` in `snake_game.dart` — triggers interstitial display
   - `_loadBannerAd()` in `game_over_screen.dart` — manages banner display

## Architecture Notes

The implementation respects your app's deliberate design constraints:
- No state management packages added
- Ad manager is kept minimal and focused
- Ads don't interfere with game logic in `game_state.dart`
- Clean separation between ad code and game mechanics

## Files Modified

```
pubspec.yaml                                    (added dependency)
lib/main.dart                                   (initialize ads)
lib/ads/ad_manager.dart                         (NEW - ad manager)
lib/game/snake_game.dart                        (show interstitial after game)
lib/ui/game_over_screen.dart                    (show banner ad)
android/app/src/main/AndroidManifest.xml        (INTERNET permission)
```
