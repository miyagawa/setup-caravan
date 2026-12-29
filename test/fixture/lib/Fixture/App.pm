package Fixture::App;
use strict;
use warnings;
use JSON::MaybeXS ();
use Path::Tiny ();
use Try::Tiny;

sub roundtrip {
    my ($class, $data) = @_;
    my $json = JSON::MaybeXS->new(canonical => 1);
    my $file = Path::Tiny->tempfile;
    $file->spew_utf8($json->encode($data));
    return try { $json->decode($file->slurp_utf8) } catch { die "decode failed: $_" };
}

1;
