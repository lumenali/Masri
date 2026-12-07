# Historical Windows backend setup

**The current Masri IPA uses Cloudflare and does not need a running PC. Follow [Cloudflare setup](Cloudflare-setup.md).** These instructions document the earlier local research backend; the current app accepts HTTPS origins only, so the old plain-HTTP LAN connection is no longer supported.


## Install and prepare

Use Windows 10/11 x64 and Python **3.11 x64** from [python.org](https://www.python.org/downloads/windows/) with the `py` launcher. Allow several GB of free disk and a few GB of available RAM; model conversion temporarily needs more memory than serving. Install the [Microsoft Visual C++ x64 runtime](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist) if CTranslate2 reports a missing DLL. There are no paid services or API accounts.

Download the source ZIP or clone [lumenali/Masri](https://github.com/lumenali/Masri). Open PowerShell in the repository folder. A path on D: is fine; these commands do not relocate any Codex storage.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Setup-Windows.ps1
```

This creates `.venv`, installs pinned Python dependencies, downloads the two revision-pinned public models from Hugging Face and converts them to local INT8 CTranslate2 format. Internet is needed for this initial setup. Weights remain in `models/`; conversions are reused on the next run. The random token is stored only in ignored `backend/masri-config.json`. No conversations are involved in setup.

To run the optional comparison benchmark, use `Setup-Windows.ps1 -Benchmark`. It additionally downloads NLLB and the comparator Marian model and installs pytest/sacrebleu. It costs no API money, but uses additional disk/bandwidth.

## Connect your iPhone on home Wi-Fi

Find your PC's IPv4 address using `ipconfig`. Use the physical Wi-Fi/Ethernet interface on the same trusted home LAN as the iPhone, for example `192.168.1.20`. Avoid VPN adapters unless you are deliberately configuring private VPN connectivity. A DHCP reservation in your router prevents the address changing.

Start the backend bound to that address:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Start-Masri.ps1 -BindAddress 192.168.1.20
```

Keep this window open and the PC awake. The startup line appears before model loading completes; allow a short warmup. Ctrl+C stops the service. Without `-BindAddress`, it binds only `127.0.0.1` for local testing and the iPhone cannot connect.

If Windows asks about firewall access, permit the **Private** home-network profile only. To create a narrowly scoped rule explicitly, open a separate PowerShell window as Administrator in this repository, change the example address and run:

```powershell
$pythonPath = (Resolve-Path .\.venv\Scripts\python.exe).Path
New-NetFirewallRule -DisplayName 'Masri home LAN' -Direction Inbound -Action Allow `
  -Protocol TCP -LocalPort 8765 -LocalAddress 192.168.1.20 `
  -RemoteAddress LocalSubnet -Profile Private -Program $pythonPath
```

No firewall rule is created automatically. Do not forward router port 8765 to the internet. HTTP exposes text and the bearer token to observers of the LAN, so use a trusted network. The token is authentication, not encryption.

Show the configuration locally:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Show-Connection.ps1 -PCAddress 192.168.1.20
```

Enter the displayed endpoint and token into the **Masri iPhone app**. Tap **Test PC translation** and allow Local Network access if iOS asks. Then tap **Save & copy keyboard setup**, switch to the Masri keyboard and tap **⚙ → Paste setup** within two minutes. The app and keyboard store their own configuration because the package avoids App Groups for free signing.

Do not post the token, commit the config file or paste it into a conversation. To rotate it, stop the service, replace the `token` value in `backend/masri-config.json` with a new random printable ASCII token (24–128 characters), restart and transfer setup again.

## Away from home

The ordinary LAN setup does not work when the PC is off or your phone is away from its network. Masri supports HTTPS origins, private RFC1918 IPv4 HTTP addresses and private overlay IPv4 addresses in `100.64.0.0/10`. An encrypted private VPN you already trust can connect your own devices without hosting a translator; check that service's current free-plan terms separately. Bind Masri to the PC's VPN address and restrict the firewall to your phone's VPN address. SideStore's local VPN used during refresh can conflict with another VPN, so refresh first and reconnect your private VPN afterwards.

For HTTPS, terminate TLS in a local reverse proxy you control and use a certificate trusted by iOS. No self-signed-certificate bypass is built into Masri. Configure that proxy to avoid access/body logs and response caching. The backend itself serves HTTP and bearer authentication; it does not operate a public TLS service or provide free always-on hosting.

## Troubleshooting

| Symptom | Check |
|---|---|
| Python launcher not found | Install Python 3.11 x64 with the launcher, reopen PowerShell |
| DLL import failure | Install the Microsoft Visual C++ x64 redistributable |
| Model download interrupted | Run setup again; downloads resume. Never delete conversation files to free space |
| Conversion fails | Ensure several GB of free RAM/disk; inspect the terminal. The model card's dependency versions can change, while this project uses tested pinned versions |
| App cannot reach PC | Exact IP/port, PC awake, service started, same Wi-Fi, Private firewall rule, no guest-network client isolation |
| App connects but keyboard does not | Enable Full Access; paste setup into the keyboard; allow paste/local-network requests; switch keyboards once |
| Keyboard shows PC busy/unavailable | English stays intact. Wait for the previous CPU request to finish and tap the EN strip to retry |
| Long copied message fails | 600 characters maximum; each translated text span must also fit the model's 256-token limit |
| Stopped service unexpectedly | Run from the terminal and inspect startup/config errors; there is deliberately no text log |

To uninstall the service, stop its terminal. Remove only the Masri checkout/venv/models if desired. Remove an explicitly created firewall rule with `Remove-NetFirewallRule -DisplayName 'Masri home LAN'`. This project does not install a background Windows service, scheduled task or startup agent.
