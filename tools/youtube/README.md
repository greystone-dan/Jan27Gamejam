# Publishing videos to YouTube

Claude writes a post (title, description, tags, time), Daniel approves it, and `youtube.py` uploads it.
Nothing is uploaded without that yes.

## One-time setup (Daniel, about 10 minutes)

Use the Google account that owns the YouTube channel.

1. Open https://console.cloud.google.com/projectcreate and make a project, for example "video upload".
2. Open https://console.cloud.google.com/apis/library/youtube.googleapis.com and press **Enable**.
3. Open https://console.cloud.google.com/auth/overview/personal and choose **Personal** mode.
   Create an OAuth client of type **Desktop app** and download its JSON file (leave it in Downloads).
   If Personal mode is not offered, choose External, then press **Publish app**. An app left in
   "Testing" signs you out every 7 days.
4. Get this folder on the PC (`git pull` in the game folder), then double-click
   `tools/youtube/sign-in.bat` and allow access in the browser. It needs Python
   (`winget install Python.Python.3.13` if missing).
5. The window prints three lines. Add them as environment variables in the Claude project's settings:
   Project settings > Environment > Cloud environment menu > gear beside the environment.
   Never paste them into a chat or the repository. Anyone using that environment can read them.

The sign-in can only upload videos and set thumbnails. It cannot edit or delete anything.
Custom thumbnails also need a phone-verified channel: https://www.youtube.com/verify

## A post

A small JSON file, kept in the project's shared folder (`youtube/posts/`). Paths are relative to the file.

```json
{
  "video": "../../videos/demo-quick-slashes.mp4",
  "title": "Cable club: quick slashes (work in progress)",
  "description": "An early look at our jam game.",
  "tags": ["gamedev", "godot", "gamejam"],
  "publish_at": "2027-01-05T17:00:00-05:00"
}
```

- `privacy`: `private` (default), `unlisted` or `public`. With `publish_at`, leave it private and
  YouTube makes it public at that time.
- `thumbnail`: optional JPG or PNG, 2 MB or less.
- `"trailer": true`: for the jam entry's trailer. Refuses links and anything under 60 seconds.
  The 30 seconds of unedited gameplay still has to be checked by eye.

```sh
python3 tools/youtube/youtube.py check POST.json          # preview, sends nothing
python3 tools/youtube/youtube.py upload POST.json --go    # upload
```

Uploads are recorded in `uploaded.json` beside the post, and the same file is not uploaded twice.
If an upload fails partway, look in YouTube Studio before trying again.
