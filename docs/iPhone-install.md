# Install Masri from Windows

Target: iPhone 14 Pro running iOS 26.5. The code uses UIKit APIs available from iOS 16, compiled as ARM64 for a physical iPhone. Forward OS compatibility is intended, but **installation and host-app behavior on an actual iOS 26.5 iPhone still require device verification**. No Mac, paid Apple membership or signing secret in GitHub is required.

## Get the unsigned IPA

Use the provided `Masri-unsigned.ipa`, or build a fresh copy:

1. Open [Build unsigned iPhone IPA](https://github.com/lumenali/Masri/actions/workflows/ios.yml).
2. Choose **Run workflow → main → Run workflow**. The public repository uses a standard macOS runner and manual dispatch only.
3. Wait for a green run. Open its **Artifacts → Masri-unsigned-iPhone**, download and extract the ZIP. It contains the IPA and `SHA256SUMS.txt`. Artifacts expire after three days; the local deliverable remains yours.
4. Optionally compare `Get-FileHash .\Masri-unsigned.ipa -Algorithm SHA256` with the included checksum.

The IPA already contains `Payload/Masri.app/PlugIns/MasriKeyboard.appex`. It has no Apple signature or provisioning profile. The installer must sign **both** the containing app and keyboard extension for your Apple Account.

## Option A: install directly with iLoader

Follow the current [SideStore Windows prerequisites](https://docs.sidestore.io/docs/installation/prerequisites.html), which link the official [iLoader release](https://github.com/nab138/iloader/releases/latest). These prerequisites recommend Apple iTunes/Apple Devices drivers on Windows. Use the upstream project rather than an IPA marketplace or a paid signing site.

1. Install the current Windows x64 iLoader and Apple device drivers.
2. Connect the iPhone by USB, unlock it, and approve **Trust This Computer**.
3. Open iLoader, select the iPhone, and sign in with your free Apple Account. Enter credentials in iLoader yourself, never into Masri or GitHub.
4. Use iLoader's **Install IPA / Import IPA / Sideload IPA** action (wording varies by version), and choose `Masri-unsigned.ipa`.
5. **Keep the keyboard extension.** If asked to remove extensions to conserve App IDs, decline for `MasriKeyboard`. Masri needs one app identifier and one extension identifier. Removing it leaves only the setup app.
6. Let iLoader re-sign both bundles, preserving the parent-child bundle identifier relationship. Do not install inside LiveContainer; a system keyboard must be installed as a real app extension.
7. On iPhone: **Settings → General → VPN & Device Management → Developer App → your Apple Account → Trust / Allow & Restart**. Follow the displayed prompts.
8. Enable **Settings → Privacy & Security → Developer Mode** if prompted; restart and confirm.

If the installer reports the OS is unsupported, use its current upstream release and troubleshooting instructions. A successful unsigned build does not bypass Apple's signing or device-service restrictions. No exploit, jailbreak, entitlement spoofing or profile bypass is included.

## Option B: SideStore for weekly refresh

Follow [SideStore's current installation guide](https://docs.sidestore.io/docs/installation/install). Install SideStore using iLoader, configure its pairing data, trust the developer, enable Developer Mode and use its required LocalDevVPN for install/refresh operations. The [prerequisites](https://docs.sidestore.io/docs/installation/prerequisites.html) explain this local VPN.

Transfer the IPA to Files on the iPhone, open SideStore, and import it with the **+ / install IPA** action in My Apps. Keep the Masri keyboard extension if SideStore offers to remove extensions. SideStore re-signs the app and extension using your account. Refresh Masri and SideStore before their displayed expiry; check that refresh actually succeeds rather than relying on background scheduling alone.

Apple's [Personal Team rules](https://developer.apple.com/help/account/basics/about-your-developer-account) include provisioning profiles that expire after seven days and up to ten registered App IDs, also expiring after seven days. Free sideloading commonly allows three active apps; SideStore itself occupies an app slot, and extensions use additional App IDs. Available slots depend on what is already installed. Expiry can make the keyboard disappear or stop launching until refreshed. Re-signing with changed identifiers or deleting the app may require keyboard setup again. Avoid unnecessary reinstallations that consume more App IDs.

Masri deliberately has no App Group, iCloud, push notification or paid capability entitlements. Settings transfer is explicit through the clipboard and separate Keychains. Full Access is a user-granted keyboard setting, not a paid developer entitlement.

## Enable and connect the keyboard

1. Complete the [Cloudflare setup](Cloudflare-setup.md). The deployed Worker runs without your PC.
2. Open the installed **Masri** app. Enter the HTTPS Worker endpoint and private token, then tap **Test translation**.
3. In iPhone Settings: **General → Keyboard → Keyboards → Add New Keyboard → Masri**.
4. Tap the added Masri keyboard and enable **Allow Full Access**. Cloudflare translation and explicit clipboard reading require it; ordinary English typing does not.
5. Return to the Masri app and tap **Save & copy keyboard setup**.
6. Focus a message or the app's practice field, use the globe to select Masri, then **⚙ → Paste setup**. Approve iOS paste permission if asked. Do this within two minutes of copying setup.
7. Switch to **Masri مصري**, type a short English sentence and pause. Confirm the real field changes to Arabic and the EN strip retains the source. Do not send until you have reviewed the text.

This version uses HTTPS only and no Local Network or arbitrary-load exceptions. No app-group entitlement needs to survive re-signing. The app and extension each use their own default Keychain access group supplied by the signer. Reinstalling or changing signing identities can lose connection settings; repeat the copy/paste setup.

## Device acceptance check

Try the following in the Masri practice field, Notes, Messages, and your chosen conversation app. App support varies; check each one you use.

- Type `Where are you now? 😂` in Masri mode and pause. The actual message field should change to Arabic, with the emoji retained.
- Continue typing, backspace, and use ◀/▶ to edit the original. Confirm it is English that you are editing.
- Toggle English to recover the source. Start a fresh Masri draft; wait for Arabic, then tap Keep. Confirm no message was sent.
- Copy an Egyptian Arabic received message, tap Read copy and read the English panel. Confirm your outgoing field did not change.
- Move the host cursor/select text/change conversation while a request is running. Confirm automatic replacement stops and unrelated text is untouched.
- Disable internet or use an invalid token temporarily. Confirm English stays editable and an error appears; restore setup. Regular English mode still works without Full Access. A quota error must keep the English draft, with no automatic retry.
- Check light/dark appearance and portrait/landscape. Hide the keyboard, reopen, and confirm the in-memory source/read panel have cleared.

Secure password fields and phone/name phone pads use Apple's keyboard, and apps can reject custom keyboards completely. Masri cannot read received conversations, monitor chat history, recover a draft after extension termination, reliably infer whether you pressed the host Send button, or guarantee unlimited document context. It only manages the short draft it created. See [Apple's custom keyboard interface rules](https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface) and [proxy editing APIs](https://developer.apple.com/documentation/uikit/handling-text-interactions-in-custom-keyboards).
