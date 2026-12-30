# 자유 연주

타이틀에서 **자유 연주**를 선택한다. 위아래로 곡과 난이도를 고르고 Z로 시작한다. 연주를 마치면 방금 고른 곡으로 돌아온다. X를 누르면 타이틀로 돌아간다. 체력이 줄지 않고 스토리의 승급, 보상, 최고 기록도 바뀌지 않는다.

스토리 곡과 개인 채보는 추가곡을 설치하지 않아도 나온다. 개인 채보는 곡 선택 화면 아래에 표시되는 폴더에 넣는다. 설정의 콤보, 판정, 키빔, FAST/SLOW 막대는 각각 끌 수 있다.

## 로컬 추가곡 만들기

추가곡 18곡의 MP3와 완성된 OSZ는 Git에 포함하지 않는다. 원본 파일 이름과 선곡 순서는 [free_tracks.py](../tools/free_tracks.py)의 SET에 있다. 원본을 가진 경우에만 다음 과정을 실행한다. 준비물은 Python 3.11과 NumPy, FFmpeg, C++17 컴파일러다.

저장소 루트에서 PowerShell로 아래 명령을 실행한다. 원본은 raw_audio 아래에 두고, 결과 파일은 기존 자유곡과 겹치지 않는지 확인한다. 같은 이름의 생성 파일은 교체된다.

```powershell
$cache = "build/features"
New-Item -ItemType Directory -Force $cache | Out-Null
g++ -O3 -ffast-math -std=c++17 tools/track_features.cpp -o "$cache/features.exe"
Get-ChildItem raw_audio -Recurse -Filter *.mp3 | ForEach-Object {
    $base = "$cache/$($_.BaseName)"
    ffmpeg -nostdin -v error -y -i $_.FullName -ar 16000 -ac 1 -f s16le "$base.pcm"
    & "$cache/features.exe" "$base.pcm" "$base.bin"
}
python tools/free_tracks.py raw_audio $cache songs/extra
godot --headless --path . res://tests/dialogue_tracks.tscn
```

분석용 복사본에서 5ms마다 여섯 주파수 대역의 에너지와 변화량을 구한다. 곡마다 정한 템포와 손 배치에 따라 강한 소리가 시작되는 지점을 고르고, 음이 이어지는 구간에 롱노트를 넣는다. 라이트에서는 일반 채보의 주요 박자를 남기고 동시 입력을 뺀다. OSZ에는 MP3 원본과 두 채보, 마지막 음의 잔향까지 재생하기 위한 곡 길이가 들어 있다.

로컬에서 Windows 빌드를 내보내면 설치된 추가곡도 함께 들어간다. 외부에 배포할 때는 각 음원의 이용 조건을 확인한다.
