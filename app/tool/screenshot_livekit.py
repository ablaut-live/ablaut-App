"""LiveKit helper for the App Store screenshots.

  token    prints a listener token for the local development server
  publish  plays a quiet tone into the demo room, so the player says "Listening"
"""

import array
import asyncio
import base64
import hashlib
import hmac
import json
import math
import sys
import time

RATE = 48000


def token(identity: str, can_publish: bool) -> str:
    def encode(data: bytes) -> bytes:
        return base64.urlsafe_b64encode(data).rstrip(b"=")

    claims = {
        "iss": "devkey",
        "sub": identity,
        "exp": int(time.time()) + 7200,
        "video": {
            "room": "demo",
            "roomJoin": True,
            "canPublish": can_publish,
            "canSubscribe": True,
        },
    }
    body = encode(b'{"alg":"HS256","typ":"JWT"}') + b"." + encode(json.dumps(claims).encode())
    # The fixed key of livekit-server --dev.
    return (body + b"." + encode(hmac.new(b"secret", body, hashlib.sha256).digest())).decode()


async def publish() -> None:
    from livekit import rtc

    room = rtc.Room()
    ended = asyncio.Event()
    room.on("disconnected", lambda *_: ended.set())
    await room.connect("ws://127.0.0.1:7880", token("speaker_demo", True))
    source = rtc.AudioSource(RATE, 1)
    await room.local_participant.publish_track(
        rtc.LocalAudioTrack.create_audio_track("demo", source)
    )
    print("Publishing", flush=True)
    size = RATE // 50
    # 200 Hz fits a 20 ms frame exactly, so one frame can repeat.
    samples = array.array(
        "h", (int(3000 * math.sin(2 * math.pi * 200 * i / RATE)) for i in range(size))
    )
    # The workflow starts it again after a lost connection.
    while not ended.is_set():
        await source.capture_frame(rtc.AudioFrame(samples.tobytes(), RATE, 1, size))


if __name__ == "__main__":
    if sys.argv[1] == "token":
        print(token("listener", False))
    else:
        asyncio.run(publish())
