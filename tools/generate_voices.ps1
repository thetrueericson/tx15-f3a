<#
.SYNOPSIS
    Genere automatiquement les annonces vocales francaises (.wav 32 kHz, 16-bit, Mono PCM)
    pour le widget F3A EdgeTX sur RadioMaster TX15.

.DESCRIPTION
    Utilise la synthese vocale Windows (System.Speech) sans aucune dependance externe.
    Les fichiers sont ecrits dans ..\SD_CARD\SOUNDS\fr\f3a\ prets a etre copies sur la carte SD.
    IMPORTANT : enregistrer ce fichier en UTF-8 avec BOM pour PowerShell 5.1 afin de preserver les accents.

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
    "prg_prom" = "Programme F F A M Promotion."
    "prg_nata" = "Programme F F A M Nationale A."
    "prg_a27"  = "Programme Nationale B, A vingt-sept."
    "prg_p27"  = "Programme F A I, P vingt-sept."
    "prg_f27"  = "Programme F A I, F vingt-sept."

    # 1. FFAM Promotion
    "pr_01" = "Un. Séquence de décollage."
    "pr_02" = "Deux. Virage trois cent soixante degrés."
    "pr_03" = "Trois. Tonneau."
    "pr_04" = "Quatre. Boucle."
    "pr_05" = "Cinq. Demi tonneau, vol sur le dos, demi tonneau."
    "pr_06" = "Six. Demi boucle, vol sur le dos, demi boucle."
    "pr_07" = "Sept. Deux tonneaux en sens opposé."
    "pr_08" = "Huit. Circuit rectangulaire d'atterrissage."
    "pr_09" = "Neuf. Atterrissage."

    # 2. FFAM Nationale A (2026-2027)
    "na_01" = "Un. Humpty Bump plus plus plus."
    "na_02" = "Deux. Demi huit cubain."
    "na_03" = "Trois. Triangle pointe en bas avec tonneau complet."
    "na_04" = "Quatre. Aileron de requin avec demi tonneau."
    "na_05" = "Cinq. Tonneau lent."
    "na_06" = "Six. Demi boucle carrée, sortie sur le dos."
    "na_07" = "Sept. Boucle tirée départ haut, sortie sur le dos."
    "na_08" = "Huit. Figure E T inversée."
    "na_09" = "Neuf. Trois tours de vrille."
    "na_10" = "Dix. Chapeau avec demi tonneau en montée."
    "na_11" = "Onze. Vol sur le dos."
    "na_12" = "Douze. Humpty Bump avec demi tonneau."
    "na_13" = "Treize. Renversement central."

    # 3. FFAM Nationale B / FAI A-27 (2026-2027)
    "a2_01" = "Un. Humpty Bump plus moins moins avec demi tonneau, sortie sur le dos."
    "a2_02" = "Deux. Trombone avec tonneau."
    "a2_03" = "Trois. Triangle avec deux quarts de tonneau, sortie sur le dos."
    "a2_04" = "Quatre. Aileron de requin inversé."
    "a2_05" = "Cinq. Tonneau quatre facettes."
    "a2_06" = "Six. Demi boucle carrée, sortie sur le dos."
    "a2_07" = "Sept. Boucle carrée sur pointe départ haut avec demi tonneau, demi tonneau, sortie sur le dos."
    "a2_08" = "Huit. Demi huit cubain départ haut."
    "a2_09" = "Neuf. Vrille trois tours."
    "a2_10" = "Dix. Chapeau avec demi tonneau."
    "a2_11" = "Onze. Deux demi tonneaux consécutifs."
    "a2_12" = "Douze. Humpty Bump plus plus plus avec demi tonneau."
    "a2_13" = "Treize. Figure M avec quarts de tonneau."
    "a2_14" = "Quatorze. Demi boucle carrée sur pointe, sortie sur le dos."
    "a2_15" = "Quinze. Boucle carrée départ haut avec demi tonneau."
    "a2_16" = "Seize. Figure E T inversée avec demi tonneau."
    "a2_17" = "Dix-sept. Boucle avec vol tranche."

    # 4. FAI P-27 (2026-2027)
    "p2_01" = "Un. Humpty Bump plus plus moins avec deux demi tonneaux opposés et deux quarts, sortie sur le dos."
    "p2_02" = "Deux. Trombone avec deux demi tonneaux opposés et tonneau."
    "p2_03" = "Trois. Triangle avec demi, deux quarts, demi tonneau, sortie sur le dos."
    "p2_04" = "Quatre. Aileron de requin inversé avec tonneau."
    "p2_05" = "Cinq. Combinaison de tonneaux : deux quarts, déclenché opposé, deux quarts opposés."
    "p2_06" = "Six. Demi boucle carrée avec tonneau, sortie sur le dos."
    "p2_07" = "Sept. Boucle carrée sur pointe départ haut avec demi, demi tonneau, sortie sur le dos."
    "p2_08" = "Huit. Demi huit cubain départ haut avec deux demi tonneaux opposés."
    "p2_09" = "Neuf. Vrilles : deux tours puis deux tours en sens opposé."
    "p2_10" = "Dix. Chapeau avec deux quarts et demi tonneau, sortie sur le dos."
    "p2_11" = "Onze. Combinaison : deux huitièmes, deux quarts opposés, deux huitièmes, sortie sur le dos."
    "p2_12" = "Douze. Humpty Bump moins plus plus avec deux quarts et demi tonneau."
    "p2_13" = "Treize. Figure M avec trois quarts, quart, quart, trois quarts de tonneau."
    "p2_14" = "Quatorze. Demi boucle carrée sur pointe avec demi, demi tonneau, sortie sur le dos."
    "p2_15" = "Quinze. Boucle carrée départ haut avec quart, vol tranche, quart de tonneau."
    "p2_16" = "Seize. Figure E T inversée avec demi tonneau et tonneau."
    "p2_17" = "Dix-sept. Boucle avec deux demi tonneaux intégrés."

    # 5. FAI F-27 (2026-2027)
    "f2_01" = "Un. Boucle carrée : déclenché, deux quarts, déclenché, deux quarts."
    "f2_02" = "Deux. Aileron de requin inversé : deux trois quarts, deux quarts, sortie sur le dos."
    "f2_03" = "Trois. Trois tonneaux en sens opposés, sortie sur le dos."
    "f2_04" = "Quatre. Figure E T : demi tonneau, quatre huitièmes de tonneau."
    "f2_05" = "Cinq. Triangle : quart intégré, trois demi tonneaux, quart intégré, sortie sur le dos."
    "f2_06" = "Six. Demi huit cubain avec déclenché."
    "f2_07" = "Sept. Boucle : demi intégré, déclenché, demi intégré."
    "f2_08" = "Huit. Demi boucle carrée : demi intégré, demi tonneau, demi intégré, sortie sur le dos."
    "f2_09" = "Neuf. Vrille : deux tours puis un tour et demi en sens opposé, sortie sur le dos."
    "f2_10" = "Dix. Trombone : trois quarts en montée, demi boucle tranche, trois quarts en descente."
    "f2_11" = "Onze. Combinaison cercle en tonneaux et boucle en tonneaux."
    "f2_12" = "Douze. Figure E T sur le dos : montée quarante-cinq degrés deux quarts, demi tonneau, sortie sur le dos."
    "f2_13" = "Treize. Gold Ball sur le dos : quart, demi intégré, demi opposé intégré, quart, sortie sur le dos."
    "f2_14" = "Quatorze. Demi boucle carrée sur pointe : quart, quart de tonneau."
    "f2_15" = "Quinze. Combinaison : trois quarts, un et demi déclenché, trois quarts, sortie sur le dos."
    "f2_16" = "Seize. Demi boucle carrée avec un tour et demi déclenché, sortie sur le dos."
    "f2_17" = "Dix-sept. Humpty Bump plus plus plus : cinq demi tonneaux dont trois intégrés."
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