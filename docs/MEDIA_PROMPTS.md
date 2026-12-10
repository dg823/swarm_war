# SWARM WAR 미디어 생성 프롬프트 (GPT용)

사운드와 영상은 GPT(또는 다른 생성 도구)로 만들어 스케치의 `data` 폴더에 넣습니다.
**파일 이름과 형식만 맞으면** 코드는 고칠 필요가 없습니다. 없는 파일은 건너뛰므로 일부만 넣어도 실행됩니다.

```
swarm_war/
  swarm_war.pde
  ...
  data/
    bgm_menu.mp3      bgm_battle.mp3
    sfx_clash.wav     sfx_death.wav     sfx_command.wav
    sfx_alert.wav     sfx_victory.wav   sfx_defeat.wav
    intro.mp4         victory.mp4
    ground.png        (선택, 없으면 noise 지형)
```

- 사운드는 `.mp3`, `.wav` 둘 다 됩니다 (이름만 같으면 확장자는 상관없음). 효과음은 짧으니 `.wav`를 권합니다.
- 영상은 **H.264 `.mp4`** (또는 `.mov`). 영상의 소리는 쓰지 않으니 없어도 됩니다.
- 폴더와 파일 이름은 **영문**이어야 합니다 (Video 라이브러리는 한글 경로를 못 읽습니다).
- 생성 도구가 정확한 길이·형식을 못 맞추면, 길게 만든 뒤 잘라서 쓰거나 변환 도구로 바꾸면 됩니다.

## 공통 분위기 (모든 프롬프트 앞에 붙여도 좋음)

> 어두운 SF 전장. 위에서 내려다본 전술 지도. 수천 개의 작은 삼각형 개체가 군대처럼 움직이는 세 종족의 군집 전쟁.
> RED 포식자(#FF4646, 빠르고 공격적), BLUE 수호자(#508CFF, 느리고 단단함), GREEN 생존자(#5AE678, 작고 민첩함).
> 화려함보다 긴장감과 규모감. 사람 목소리, 가사, 실존 브랜드·캐릭터 없음.

---

## 1. 배경 음악

### `bgm_menu.mp3` — 설정 화면 (전투 전 대기)

```
Create a seamless looping background music track for the setup screen of a sci-fi swarm war simulation game.
Mood: calm but ominous, the quiet before a large battle; dark ambient synth pads, a slow pulsing low bass,
distant metallic textures, sparse soft arpeggio. Tempo about 80 BPM, key D minor.
Length 60-90 seconds, the end must loop back into the start without a gap or a fade.
No vocals, no lyrics, no sudden hits. Leave headroom (peak around -3 dBFS) because sound effects play on top.
Export as MP3, 44.1 kHz stereo, 192 kbps or higher.
```

### `bgm_battle.mp3` — 전투 중 (교전이 많을수록 코드가 볼륨을 올린다)

```
Create a seamless looping battle music track for a top-down sci-fi swarm war simulation where thousands of
units clash. Mood: tense, driving, strategic rather than heroic. Hybrid of electronic and orchestral:
low taiko-like war drums, pulsing synth bass ostinato, staccato low strings, metallic percussion,
rising tension without a big climax so it can loop for minutes.
Tempo about 120 BPM, key D minor (same key as the menu track).
Length 90-120 seconds, the end must loop seamlessly into the start (no fade in/out).
Keep the dynamics fairly even; the game changes the volume itself depending on battle intensity.
No vocals or lyrics. Peak around -3 dBFS. Export as MP3, 44.1 kHz stereo, 192 kbps or higher.
```

## 2. 효과음 (짧고 자주 겹치므로 가볍고 깔끔하게)

### `sfx_clash.wav` — 교전 타격 (최대 1초에 약 10번 재생)

```
Short sci-fi combat impact sound for many small swarm units hitting each other: a quick energy zap
with a light metallic click. Duration 0.15-0.3 seconds, sharp attack, fast decay, no reverb tail.
Mid-high frequency so it does not mud the music. Mono, 44.1 kHz, 16-bit WAV, normalized to -6 dBFS.
```

### `sfx_death.wav` — 개체 사망

```
Short sound of a tiny sci-fi drone unit being destroyed: a small digital pop that dissolves into
crackling static. Duration 0.3-0.5 seconds, soft enough to play several times per second.
Mono, 44.1 kHz, 16-bit WAV, normalized to -6 dBFS.
```

### `sfx_command.wav` — 지휘 명령 / 전투 시작 버튼

```
Clean sci-fi UI confirmation sound for issuing a command to an army: two quick rising synth blips
with a soft radio-click at the start. Duration 0.2-0.4 seconds. Mono, 44.1 kHz, 16-bit WAV, -6 dBFS.
```

### `sfx_alert.wav` — 주요 교전 경보 (큰 전투가 새로 시작될 때, 8초에 한 번까지)

```
Tactical warning alert for a war room screen when a major battle breaks out: a low two-tone
pulsing alarm with a short radar sweep, urgent but not harsh. Duration 1.0-1.5 seconds, clean ending.
Mono or stereo, 44.1 kHz, 16-bit WAV, -6 dBFS.
```

### `sfx_victory.wav` — 승리 (관찰 모드에서는 결과가 나오면 항상 이것)

```
Short triumphant sci-fi victory sting: a bright rising synth brass chord with a deep impact underneath
and a shimmering tail. Duration 3-5 seconds, ends with a natural fade.
Stereo, 44.1 kHz, 16-bit WAV, normalized to -3 dBFS. No vocals.
```

### `sfx_defeat.wav` — 패배 (지휘하던 종족이 지거나 멸종했을 때)

```
Short somber sci-fi defeat sting: a slow descending detuned synth chord over a fading low drone,
like a command center losing signal, ending in faint static. Duration 3-4 seconds.
Stereo, 44.1 kHz, 16-bit WAV, normalized to -3 dBFS.
```

## 3. 영상

### `intro.mp4` — 설정 화면 뒤에 반복 재생 (위에 메뉴 글자가 올라간다)

```
A seamless looping 15-second background video for the setup screen of a sci-fi swarm war simulation.
Top-down view of a dark tactical battlefield map at night: faint topographic contour lines, a subtle grid,
scattered dark rocks. Three huge swarms of thousands of tiny glowing triangles flow slowly across the map
like flocks of birds: red (#FF4646) from the left, blue (#508CFF) from the top, green (#5AE678) from the right.
Small sparks where the swarms touch. Slow, smooth camera drift, no cuts.
Keep the overall image dark (mostly near-black, average brightness low) and the center calm,
because white menu text is drawn on top. No text, no logos, no people, no UI.
1920x1080, 30 fps, H.264 MP4, no audio. The last frame must match the first frame so it loops seamlessly.
```

### `victory.mp4` — 결과 화면에 한 번 재생 (코드가 승리 종족 색으로 물들여 '더하기'로 합성)

```
A 6-second celebratory light effect video on a PURE BLACK background, for compositing with additive blending.
A burst of white and pale gold energy expanding from the center: a bright shockwave ring, fine particles and
light streaks flying outward, then slowly fading. Mostly grayscale/white light (the game tints it with the
winning team's color), everything outside the light must stay pure black (#000000).
Keep the middle third of the frame less bright, because the result title text appears there.
No text, no logos, no characters. 1920x1080, 30 fps, H.264 MP4, no audio, ends fading to black.
```

> 검은 배경이 중요합니다. 코드는 영상의 밝은 부분만 더하므로 검은 부분은 투명하게 보이고, 흰 빛은 RED/BLUE/GREEN 색으로 바뀝니다.

## 4. (선택) 지형 그림 `ground.png`

없으면 noise로 시드마다 다른 등고선 지형을 만듭니다. 그림을 넣으면 코드가 흑백으로 바꾼 뒤 어두운 남색으로 다시 칠해서 씁니다.

```
Top-down single-image texture of a barren alien battlefield terrain for a tactical map,
viewed straight from above: cracked dry ground, shallow craters, rocky ridges, faint erosion channels.
Neutral gray tones, even lighting with no strong shadows or highlights, no objects, no text.
Aspect ratio 16:10, at least 1600x1000 pixels, PNG.
```

## 영상이 GIF로 나왔을 때

Video 라이브러리는 GIF를 재생하지 못하므로 MP4로 바꿉니다. GPT가 만든 GIF는 초당 1~2장이라 그대로 바꾸면 뚝뚝 끊기므로,
ffmpeg의 움직임 보간(`minterpolate`)으로 사이 프레임을 만들어 30fps로 만듭니다. 현재 `data/`의 두 영상이 이렇게 만든 것입니다.

```
# 인트로 : 프레임 간격 0.8초 GIF -> 30fps. 처음 프레임을 끝에 한 번 더 붙여(목록 파일) 반복 이음새까지 보간한다
ffmpeg -f concat -safe 0 -i intro_list.txt -vf "fps=1.25,minterpolate=fps=30:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1,trim=duration=12.8,setpts=PTS-STARTPTS,format=yuv420p" -an -c:v libx264 -preset veryfast -crf 20 -movflags +faststart intro.mp4

# 승리 : 0.7초 간격 GIF -> 30fps, 거의 검은 부분은 완전한 검정으로, 1920x1080
ffmpeg -f concat -safe 0 -i victory_list.txt -vf "fps=10/7,minterpolate=fps=30:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1,lutrgb=r='max(0,(val-10)*255/245)':g='max(0,(val-10)*255/245)':b='max(0,(val-10)*255/245)',scale=1920:-2:flags=lanczos,pad=1920:1080:(ow-iw)/2:(oh-ih)/2:black,format=yuv420p" -an -c:v libx264 -preset veryfast -crf 18 -movflags +faststart victory.mp4
```

목록 파일(`intro_list.txt`)은 GIF를 `ffmpeg -i intro.gif -vsync 0 ifr/%02d.png`로 풀어 놓은 프레임을 `file 'ifr/01.png'` / `duration 0.8` 순서로 적은 것입니다.

## 넣은 뒤 확인

1. Processing에서 실행 → 설정 화면 뒤에 인트로 영상, 메뉴 음악이 나오면 성공.
2. 전투 중 화면 오른쪽 위 **음향 스코프**에 파형이 보이고 "BGM 전투"로 바뀝니다 (가로 1400px 이상 화면).
3. `U`로 소리를 끄고 켤 수 있고, 켤 때 나오는 안내에 읽은 사운드 파일 수(예: `사운드 8/8`)가 나옵니다.
4. 결과 화면(승패가 나는 모드)에서 승리 영상이 종족 색으로 합성되면 성공.
