#!/usr/bin/perl
# Writes a 16-bit stereo 44.1 kHz WAV with a 30 Hz sine.
# Usage: make-tone.pl <level_dBFS> <seconds> <out.wav>
# Example: make-tone.pl -70 60 tone.wav
use strict;
use warnings;

my ($db, $secs, $out) = @ARGV;
die "usage: $0 <level_dBFS> <seconds> <out.wav>\n" unless defined $out;
die "level must be negative (dBFS)\n" unless $db < 0;

my $sr     = 44100;
my $period = 1470;                      # 44100 / 30 Hz
my $amp    = 32767 * 10 ** ($db / 20);
my $pi     = 4 * atan2(1, 1);

my $one = '';
for my $i (0 .. $period - 1) {
    my $s = int(sprintf('%.0f', $amp * sin(2 * $pi * $i / $period)));
    $one .= pack('s<s<', $s, $s);
}
my $frames = int($secs * $sr / $period) * $period;
my $data   = $one x ($frames / $period);
my $len    = length $data;

open my $fh, '>:raw', $out or die "$out: $!\n";
print $fh 'RIFF', pack('V', 36 + $len), 'WAVE',
          'fmt ', pack('VvvVVvv', 16, 1, 2, $sr, $sr * 4, 4, 16),
          'data', pack('V', $len), $data;
close $fh or die "$out: $!\n";
printf "%s: %d s, %.1f dBFS (peak %.1f LSB)\n", $out, $frames / $sr, $db, $amp;
