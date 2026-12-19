<#
.SYNOPSIS
    Genere automatiquement les annonces vocales francaises (.wav 32 kHz, 16-bit, Mono PCM)
    pour le widget F3A EdgeTX sur RadioMaster TX15.

.DESCRIPTION
    Utilise la synthese vocale Windows (System.Speech) sans aucune dependance externe.
    Les fichiers sont ecrits dans ..\SD_CARD\SOUNDS\fr\f3a\ prets a etre copies sur la carte SD.

.PARAMETER Rate
    Vitesse de diction (-10 a +10). Par defaut : 1 (legerement dynamique pour le vol F3A).

.PARAMETER OutputDir
    Dossier de sortie. Par defaut : ..\SD_CARD\SOUNDS\fr\f3a
#>
param(
    [int]$Rate = 1,
    [string]$OutputDir = (Join-Path $PSScriptRoot "..\SD_CARD\SOUNDS\fr\f3a")
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Speech

$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer

# Selectionne automatiquement une voix francaise installee sur Windows
$frVoice = $synth.GetInstalledVoices() |
    Where-Object { $_.Enabled -and $_.VoiceInfo.Culture.Name -like "fr-*" } |
    Select-Object -First 1

if ($null -ne $frVoice) {
    $synth.SelectVoice($frVoice.VoiceInfo.Name)
    Write-Host "Voix selectionnee : $($frVoice.VoiceInfo.Name) ($($frVoice.VoiceInfo.Culture.Name))" -ForegroundColor Cyan
} else {
    Write-Warning "Aucune voix francaise SAPI detectee sur Windows. Utilisation de la voix par defaut."
    Write-Warning "Astuce : Parametres Windows -> Heure et langue -> Voix -> Ajouter Francais (France)."
}

$synth.Rate = $Rate
$synth.Volume = 100

if (-not (Test-Path $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}

# Format audio officiel EdgeTX : 32 kHz, 16 bits, Mono, PCM
$audioFmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(
    32000,
    [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen,
    [System.Speech.AudioFormat.AudioChannel]::Mono
)

$prompts = [ordered]@{
    # Noms des programmes
    "prg_prom" = "Programme F F A M Promotion"
    "prg_nata" = "Programme F F A M Nationale A"
    "prg_a27"  = "Programme Nationale B, A vingt-sept"
    "prg_p27"  = "Programme F A I, P vingt-sept"
    "prg_f27"  = "Programme F A I, F vingt-sept"

    # 1. FFAM Promotion
    "pr_01" = "Un. Sequence de decollage."
    "pr_02" = "Deux. Virage trois cent soixante degres."
    "pr_03" = "Trois. Tonneau."
    "pr_04" = "Quatre. Boucle."
    "pr_05" = "Cinq. Demi tonneau, vol dos, demi tonneau."
    "pr_06" = "Six. Demi boucle, vol dos, demi boucle."
    "pr_07" = "Sept. Deux tonneaux en sens oppose."
    "pr_08" = "Huit. Circuit rectangulaire d'atterrissage."
    "pr_09" = "Neuf. Atterrissage."

    # 2. FFAM Nationale A (2026-2027)
    "na_01" = "Un. Humpty Bump plus plus plus."
    "na_02" = "Deux. Demi huit cubain."
    "na_03" = "Trois. Triangle pointe en bas avec tonneau complet."
    "na_04" = "Quatre. Aileron de requin avec demi tonneau."
    "na_05" = "Cinq. Tonneau lent."
    "na_06" = "Six. Demi boucle carree, sortie dos."
    "na_07" = "Sept. Boucle tiree depart haut, sortie dos."
    "na_08" = "Huit. Figure E T inverse."
    "na_09" = "Neuf. Trois tours de vrille."
    "na_10" = "Dix. Chapeau avec demi tonneau en montee."
    "na_11" = "Onze. Vol dos."
    "na_12" = "Douze. Humpty Bump avec demi tonneau."
    "na_13" = "Treize. Renversement central."

    # 3. FFAM Nationale B / FAI A-27 (2026-2027)
    "a2_01" = "Un. Humpty Bump plus moins moins avec demi tonneau, sortie dos."
    "a2_02" = "Deux. Trombone avec tonneau."
    "a2_03" = "Trois. Triangle avec deux quarts de tonneau, sortie dos."
    "a2_04" = "Quatre. Aileron de requin inverse."
    "a2_05" = "Cinq. Tonneau quatre facettes."
    "a2_06" = "Six. Demi boucle carree, sortie dos."
    "a2_07" = "Sept. Boucle carree sur pointe depart haut avec demi tonneau, demi tonneau, sortie dos."
    "a2_08" = "Huit. Demi huit cubain depart haut."
    "a2_09" = "Neuf. Vrille trois tours."
    "a2_10" = "Dix. Chapeau avec demi tonneau."
    "a2_11" = "Onze. Deux demi tonneaux consecutifs."
    "a2_12" = "Douze. Humpty Bump plus plus plus avec demi tonneau."
    "a2_13" = "Treize. Figure M avec quarts de tonneau."
    "a2_14" = "Quatorze. Demi boucle carree sur pointe, sortie dos."
    "a2_15" = "Quinze. Boucle carree depart haut avec demi tonneau."
    "a2_16" = "Seize. Figure E T inverse avec demi tonneau."
    "a2_17" = "Dix-sept. Boucle avec vol tranche."

    # 4. FAI P-27 (2026-2027)
    "p2_01" = "Un. Humpty Bump plus plus moins avec deux demi tonneaux opposes et deux quarts, sortie dos."
    "p2_02" = "Deux. Trombone avec deux demi tonneaux opposes et tonneau."
    "p2_03" = "Trois. Triangle avec demi, deux quarts, demi tonneau, sortie dos."
    "p2_04" = "Quatre. Aileron de requin inverse avec tonneau."
    "p2_05" = "Cinq. Combinaison de tonneaux : deux quarts, declenche oppose, deux quarts opposes."
    "p2_06" = "Six. Demi boucle carree avec tonneau, sortie dos."
    "p2_07" = "Sept. Boucle carree sur pointe depart haut avec demi, demi tonneau, sortie dos."
    "p2_08" = "Huit. Demi huit cubain depart haut avec deux demi tonneaux opposes."
    "p2_09" = "Neuf. Vrilles : deux tours puis deux tours en sens oppose."
    "p2_10" = "Dix. Chapeau avec deux quarts et demi tonneau, sortie dos."
    "p2_11" = "Onze. Combinaison : deux huitiemes, deux quarts opposes, deux huitiemes, sortie dos."
    "p2_12" = "Douze. Humpty Bump moins plus plus avec deux quarts et demi tonneau."
    "p2_13" = "Treize. Figure M avec trois quarts, quart, quart, trois quarts de tonneau."
    "p2_14" = "Quatorze. Demi boucle carree sur pointe avec demi, demi tonneau, sortie dos."
    "p2_15" = "Quinze. Boucle carree depart haut avec quart, vol tranche, quart de tonneau."
    "p2_16" = "Seize. Figure E T inverse avec demi tonneau et tonneau."
    "p2_17" = "Dix-sept. Boucle avec deux demi tonneaux integres."

    # 5. FAI F-27 (2026-2027)
    "f2_01" = "Un. Boucle carree : declenche, deux quarts, declenche, deux quarts."
    "f2_02" = "Deux. Aileron de requin inverse : deux trois quarts, deux quarts, sortie dos."
    "f2_03" = "Trois. Trois tonneaux en sens opposes, sortie dos."
    "f2_04" = "Quatre. Figure E T : demi tonneau, quatre huitiemes de tonneau."
    "f2_05" = "Cinq. Triangle : quart integre, trois demi tonneaux, quart integre, sortie dos."
    "f2_06" = "Six. Demi huit cubain avec declenche."
    "f2_07" = "Sept. Boucle : demi integre, declenche, demi integre."
    "f2_08" = "Huit. Demi boucle carree : demi integre, demi tonneau, demi integre, sortie dos."
    "f2_09" = "Neuf. Vrille : deux tours puis un tour et demi en sens oppose, sortie dos."
    "f2_10" = "Dix. Trombone : trois quarts en montee, demi boucle tranche, trois quarts en descente."
    "f2_11" = "Onze. Combinaison cercle en tonneaux et boucle en tonneaux."
    "f2_12" = "Douze. Figure E T dos : montee quarante-cinq degres deux quarts, demi tonneau, sortie dos."
    "f2_13" = "Treize. Gold Ball dos : quart, demi integre, demi oppose integre, quart, sortie dos."
    "f2_14" = "Quatorze. Demi boucle carree sur pointe : quart, quart de tonneau."
    "f2_15" = "Quinze. Combinaison : trois quarts, un et demi declenche, trois quarts, sortie dos."
    "f2_16" = "Seize. Demi boucle carree avec un tour et demi declenche, sortie dos."
    "f2_17" = "Dix-sept. Humpty Bump plus plus plus : cinq demi tonneaux dont trois integres."
}

$count = 0
foreach ($key in $prompts.Keys) {
    $wavPath = Join-Path $OutputDir "$key.wav"
    $synth.SetOutputToWaveFile($wavPath, $audioFmt)
    $synth.Speak($prompts[$key])
    $count++
}

$synth.SetOutputToNull()
$synth.Dispose()

Write-Host "Termine : $count fichiers WAV generes dans $OutputDir" -ForegroundColor Green
