// SPDX-License-Identifier: Apache-2.0
// ============================================================================================
//  CUELINE RELEASE INFO -- THE ONE PLACE TO BUMP WHEN A NEW VERSION IS PUBLISHED.
//
//  Every version number, build id, download link and "what's new" text on the site is filled
//  from this object (elements marked data-rel="..." / data-rel-href="..." in the HTML).
//  The builder itself reads ../config.json (written by tools/sync_from_repo.py); its
//  "version_label" must name the same version as `version` below. tools/check_site.mjs checks it.
//
//  To publish 2.5: change the values below, replace config.json + cueline.delta (+ py/ if the
//  builder changed) with the 2.5 ones, run tools/run_test.sh, then deploy the folder.
// ============================================================================================
window.CUELINE_RELEASE = {
  version: '2.4',                               // shown as "Cueline 2.4"
  tag: 'v2.4.0',                                // GitHub release tag (download links)
  buildId: 'Cueline-2.4 40366745',              // what UTILITY > INFO > BUILD shows after installing
  main: '2.32',                                 // device version, MAIN
  gui: '2.26',                                  // device version, GUI
  installsOver: 'Cueline 2.3.1, 2.3, 2.2, 2.1.1 or 2.1',   // older versions it installs straight over
  exeSha256: '453bd0bdd82fabb14c78af3748424165c931213003f442422d164793848d825d',   // CuelineBuilder.exe
  macSha256: '7a59dc96a80a5357a50b53e315458a67911bfa8bee7f0f5c419e81af78d6e582',   // CuelineBuilder-macOS.zip
  summary: 'A small maintenance release on top of 2.3.1: no new features.',
  whatsNew: [                                   // [title, text] pairs for the landing page
    ['Fast second tap on a touch control (fixed)',
      'A quick double tap on KEY SHIFT +1 / −1 over open BEAT LOOP / BEAT JUMP pads could set a loop or jump beats. Such a tap is now ignored.'],
    ['Phase meter and scrolling waveform (hardening)',
      'The meter’s view change needs two frames that agree; the hardware-scrolled waveform uses the frame’s own time stamp.'],
    ['Preview decoder (hardening)',
      'Malformed FLAC / WAV files are refused instead of being read past a buffer.'],
    ['Small display fixes',
      'The PREVIEW playhead at the end of a track, five-digit numbers, the spinner under EMPTY.'],
  ],
  repo: 'https://github.com/feers77/cueline',
};
