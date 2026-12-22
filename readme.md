# HTREAML - HTML Stream a not-served Jellyfin alternative

<table> <tr> <td align="center" width="80%">
<img src="https://raw.githubusercontent.com/praxham/htreaml/refs/heads/main/desktop-screenshot.png"/></td>
<td align="center" width="20%"> <img src="https://raw.githubusercontent.com/praxham/htreaml/refs/heads/main/mobile-screenshot.png"/></tr> </table>

It is a Jellyfin/Netflix/Apple TV Streaming or any streaming platform for that matter alternative without any Docker container or any "server" for that matter. Place the index.html and update-media script file in the folder of which movies and series you wanna watch from the browser (can be accessed on other devices also) and run the updater script (for Linux, macOS and Windows via Git Bash), then open index.html in any modern browser. With the help of SMB you can access it on other computers on the same network too.

> [!WARNING]
> This is not "served" HTML, hence there's no encryption or security. If you plan to use it on a network, please use it on top of SMB or any other file sharing protocol with a robust password. The lack of encryption and security is a design decision. I didn't want to give people PTSD of Netflix or Prime Video or any other "cloud" for that matter, and wanted to keep the setup simple and "customizable". For me, the part of "signing in", even on a local network I know for sure is secure, is dumb. If you want security built into it, feel free to fork and add it yourself or ask an LLM to do it.

> [!IMPORTANT]
> Since it's not served, the website doesn't notice when the folder contents change. Run the updater script again after adding movies or episodes. The script only adds new files, so if you move, rename or delete something, remove its old entry from index.html yourself. This is meant to be used where folder contents don't change that much, or where you can easily stick the updater script into the process that changes them. This was crucial to achieve the "no server" build: there's no actively running code, cron or server listening for changes. This solution only uses "compute" when you actually want it to update.
>
> 🎬 Captions & formats: No server means no transcoding, and adding captions would need complex conversion. For the best experience, copy the playing video's link into VLC, or use an "Open in VLC" browser extension (needs VLC running in the background). VLC plays almost any format, with caption files.

Run these commands in the folder you wanna turn into an HTML streaming library. They won't overwrite files you already have.

## Windows installation (in Git Bash)

```
$tmp = Join-Path $env:TEMP "htreaml_$(Get-Random)"
git clone https://github.com/praxham/htreaml $tmp

foreach ($f in "index.html", "update-media.ps1") {
    if (-not (Test-Path $f)) { Copy-Item "$tmp\$f" . }
}
Remove-Item $tmp -Recurse -Force

powershell -ExecutionPolicy Bypass -File .\update-media.ps1
```

## Linux/macOS installation

```
tmp="$(mktemp -d)" && \
git clone https://github.com/praxham/htreaml "$tmp" && \
for f in index.html update-media.sh; do [ -e "$f" ] || cp "$tmp/$f" .; done && \
rm -rf "$tmp" && \
bash update-media.sh
```

## Good to know

- **Folders:** a single video (or a folder with one video) is a movie. A folder with two or more videos is a series.
- **Posters:** add image links to `poster_image_file_url` in index.html. Online posters need internet.
- **Formats:** what plays depends on your browser. MP4 (H.264 + AAC) is the safest. AVI won't play, and some MKV files or audio tracks won't either.

## You might also like

- [HTMLLERY](https://github.com/praxham/htmllery) - my not-served Immich alternative, for photos and videos.
- [HTMUSICL](https://github.com/praxham/htmusicl) - my not-served Navidrome alternative, for music and albums.
