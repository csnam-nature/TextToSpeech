package kr.naturetec.read_aloud

import com.ryanheise.audioservice.AudioServiceActivity

// audio_service가 화면이 꺼진 동안에도 같은 Flutter 엔진을 쓰도록 함.
class MainActivity : AudioServiceActivity()
