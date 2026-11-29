# Nội dung nguyên bản, giọng tổng hợp Windows local; chỉ tạo file minh họa có quyền dùng.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$dir=Join-Path $root 'private-media\samples';New-Item -ItemType Directory -Force $dir|Out-Null
Add-Type -AssemblyName System.Speech
$synth=New-Object System.Speech.Synthesis.SpeechSynthesizer
try{
 $synth.SelectVoice('Microsoft Zira Desktop');$synth.Rate=-1
 $synth.SetOutputToWaveFile((Join-Path $dir 'morning-at-the-cafe.wav'))
 $synth.Speak('Good morning. I would like a cup of tea, please. Could I have some milk with it? Thank you. I will sit by the window.')
 $synth.SetOutputToNull()
}finally{$synth.Dispose()}
Write-Output 'Created original local speech sample in private-media/samples; no external TTS call.'
