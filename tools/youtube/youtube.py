#!/usr/bin/env python3
"""Publish our game videos to YouTube. Python standard library only; see README.md.

  sign-in [client_secret.json]   once, on a computer with a web browser
  check POST.json                show exactly what would be uploaded; sends nothing
  upload POST.json --go          upload it (only after Daniel has approved that post)
"""
import argparse, base64, datetime, hashlib, http.server, json, os, re, secrets
import shutil, subprocess, sys, urllib.error, urllib.parse, urllib.request, webbrowser
from pathlib import Path

SCOPE = "https://www.googleapis.com/auth/youtube.upload"  # upload only: cannot edit or delete videos
AUTH_URL = "https://accounts.google.com/o/oauth2/v2/auth"
TOKEN_URL = "https://oauth2.googleapis.com/token"
API = "https://www.googleapis.com/upload/youtube/v3"
NAMES = ("YOUTUBE_CLIENT_ID", "YOUTUBE_CLIENT_SECRET", "YOUTUBE_REFRESH_TOKEN")
SAVED = Path.home() / ".youtube-upload.json"


def die(message):
    sys.exit("Error: " + message)


def send(url, data, headers, method="POST"):
    request = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=600) as reply:
            return reply.headers, json.loads(reply.read() or b"{}")
    except urllib.error.HTTPError as error:
        die(f"Google answered {error.code}: {error.read().decode(errors='replace')[:800]}")
    except urllib.error.URLError as error:
        die(f"could not reach Google ({error.reason})")


def token(form):
    return send(TOKEN_URL, urllib.parse.urlencode(form).encode(),
                {"Content-Type": "application/x-www-form-urlencoded"})[1]


def sign_in(client_file):
    if not client_file:
        found = sorted((Path.home() / "Downloads").glob("client_secret*.json"), key=os.path.getmtime)
        if not found:
            die("no client_secret*.json in Downloads; pass its path after sign-in")
        client_file = found[-1]
    client = json.loads(Path(client_file).read_text(encoding="utf-8")).get("installed")
    if not client:
        die("that file is not a 'Desktop app' OAuth client")
    state, verifier, got = secrets.token_urlsafe(24), secrets.token_urlsafe(64), {}

    class Back(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            query = dict(urllib.parse.parse_qsl(urllib.parse.urlparse(self.path).query))
            if query.get("state") == state:
                got.update(query)
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.end_headers()
            self.wfile.write(b"Done. Close this tab and go back to the black window.")

        def log_message(self, *args):
            pass

    server = http.server.HTTPServer(("127.0.0.1", 0), Back)
    redirect = f"http://127.0.0.1:{server.server_port}"
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
    url = AUTH_URL + "?" + urllib.parse.urlencode({
        "client_id": client["client_id"], "redirect_uri": redirect, "response_type": "code",
        "scope": SCOPE, "state": state, "access_type": "offline", "prompt": "consent",
        "code_challenge": challenge, "code_challenge_method": "S256"})
    print("Your browser should open. If it does not, paste this into it:\n" + url)
    webbrowser.open(url)
    while not got:
        server.handle_request()
    if "code" not in got:
        die("sign-in was cancelled: " + got.get("error", "unknown"))
    reply = token({"client_id": client["client_id"], "client_secret": client["client_secret"],
                   "code": got["code"], "code_verifier": verifier,
                   "grant_type": "authorization_code", "redirect_uri": redirect})
    values = dict(zip(NAMES, (client["client_id"], client["client_secret"], reply["refresh_token"])))
    SAVED.write_text(json.dumps(values), encoding="utf-8")
    print("\nSigned in. Add these three lines to the project's environment variables.")
    print("Put them in the settings page only, never in a chat or in the repository.\n")
    for name, value in values.items():
        print(f"{name}={value}")
    print(f"\nA copy is saved in {SAVED}")


def access_token():
    values = {name: os.environ.get(name) for name in NAMES}
    if not all(values.values()) and SAVED.exists():
        values = json.loads(SAVED.read_text(encoding="utf-8"))
    missing = [name for name in NAMES if not values.get(name)]
    if missing:
        die("not signed in; missing " + ", ".join(missing))
    return token({"client_id": values[NAMES[0]], "client_secret": values[NAMES[1]],
                  "refresh_token": values[NAMES[2]], "grant_type": "refresh_token"})["access_token"]


def seconds(video):
    if not shutil.which("ffprobe"):
        return None
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                          "-of", "csv=p=0", str(video)], capture_output=True, text=True)
    try:
        return float(out.stdout)
    except ValueError:
        die(f"{video.name} does not look like a playable video")


def load(post_file):
    """Read a post, check it, and return (post, video, thumbnail, request body)."""
    post_file = Path(post_file).resolve()
    post = json.loads(post_file.read_text(encoding="utf-8"))
    known = {"video", "thumbnail", "title", "description", "tags", "privacy", "publish_at", "trailer"}
    if set(post) - known:
        die("unknown fields: " + ", ".join(sorted(set(post) - known)))
    # Paths in a post are relative to the post file.
    video = post_file.parent / post.get("video", "")
    if not video.is_file():
        die(f"video not found: {video}")
    thumb = post_file.parent / post["thumbnail"] if post.get("thumbnail") else None
    if thumb and (not thumb.is_file() or thumb.stat().st_size > 2 * 1024 * 1024):
        die("thumbnail must be an existing JPG or PNG of 2 MB or less")
    title, text = post.get("title", "").strip(), post.get("description", "")
    if not title or len(title) > 100 or len(text.encode()) > 5000 or re.search("[<>]", title + text):
        die("title (1-100 characters) and description (up to 5000 bytes) cannot contain < or >")
    privacy = post.get("privacy", "private")
    if privacy not in ("private", "unlisted", "public"):
        die("privacy must be private, unlisted or public")
    status = {"privacyStatus": privacy, "selfDeclaredMadeForKids": False,
              "containsSyntheticMedia": False}  # gameplay and game art, not realistic fake footage
    if post.get("publish_at"):
        when = datetime.datetime.fromisoformat(post["publish_at"].replace("Z", "+00:00"))
        if when.tzinfo is None or when <= datetime.datetime.now(datetime.timezone.utc):
            die("publish_at needs a time zone (like -05:00) and must be in the future")
        if privacy != "private":
            die("a scheduled post must have privacy private; YouTube makes it public at that time")
        status["publishAt"] = when.astimezone(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    if post.get("trailer"):  # jam rules for the trailer (docs/JAM_RULES.md section 4)
        if re.search(r"https?://|www\.|\b\w+\.(com|io|gg|ly|net|org)\b|\bDM\b", title + " " + text, re.I):
            die("the jam forbids links and 'DM for a build' in the trailer's text")
        length = seconds(video)
        if length is None:
            die("install ffmpeg to check the trailer's length")
        if length < 60:
            die(f"the jam needs a trailer of at least 60 seconds; this is {length:.1f}")
    body = {"snippet": {"title": title, "description": text, "tags": post.get("tags", []),
                        "categoryId": "20"},  # Gaming
            "status": status}
    return post, video, thumb, body


def show(video, thumb, body):
    length = seconds(video)
    print(f"video:     {video.name} ({video.stat().st_size / 1e6:.1f} MB"
          + (f", {length:.0f} s)" if length else ")"))
    print(f"thumbnail: {thumb.name if thumb else '(YouTube picks a frame)'}")
    print(json.dumps(body, indent=2, ensure_ascii=False))


def upload(post_file, go, log_file, again):
    post, video, thumb, body = load(post_file)
    show(video, thumb, body)
    if not go:
        print("\nNothing was sent. Add --go to upload.")
        return
    data = video.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    log_file = Path(log_file) if log_file else Path(post_file).resolve().parent / "uploaded.json"
    log = json.loads(log_file.read_text(encoding="utf-8")) if log_file.exists() else {}
    if digest in log and not again:
        die(f"this video was already uploaded: {log[digest]['url']} (use --again to repeat)")
    auth = {"Authorization": "Bearer " + access_token()}
    headers, _ = send(API + "/videos?uploadType=resumable&part=snippet,status",
                      json.dumps(body).encode(),
                      {**auth, "Content-Type": "application/json; charset=UTF-8",
                       "X-Upload-Content-Type": "video/*", "X-Upload-Content-Length": str(len(data))})
    _, made = send(headers["Location"], data, {**auth, "Content-Type": "video/*"}, "PUT")
    url = "https://youtu.be/" + made["id"]
    # Log before the thumbnail, so a thumbnail failure never leads to a second upload.
    log[digest] = {"url": url, "file": video.name, "title": body["snippet"]["title"],
                   "uploaded": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds")}
    log_file.write_text(json.dumps(log, indent=2), encoding="utf-8")
    got = made.get("status", {}).get("privacyStatus")
    print(f"\nUploaded: {url}  (YouTube says: {got})")
    if got != body["status"]["privacyStatus"]:
        print("WARNING: that is not the visibility we asked for. Check it in YouTube Studio.")
    if thumb:
        kind = "image/png" if thumb.suffix.lower() == ".png" else "image/jpeg"
        send(f"{API}/thumbnails/set?videoId={made['id']}&uploadType=media",
             thumb.read_bytes(), {**auth, "Content-Type": kind})
        print("Thumbnail set.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("sign-in").add_argument("client_file", nargs="?")
    for name in ("check", "upload"):
        sub = commands.add_parser(name)
        sub.add_argument("post")
        if name == "upload":
            sub.add_argument("--go", action="store_true")
            sub.add_argument("--log", help="upload record (default: uploaded.json beside the post)")
            sub.add_argument("--again", action="store_true", help="upload a file that was already uploaded")
    args = parser.parse_args()
    if args.command == "sign-in":
        sign_in(args.client_file)
    elif args.command == "check":
        show(*load(args.post)[1:])
    else:
        upload(args.post, args.go, args.log, args.again)


if __name__ == "__main__":
    main()
