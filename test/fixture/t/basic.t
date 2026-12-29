use Test2::V0;
use Fixture::App;

is(Fixture::App->roundtrip({ a => [1, 2, 3] }), { a => [1, 2, 3] }, 'JSON round trip through a file');
is(JSON::MaybeXS::JSON(), 'Cpanel::JSON::XS', 'the XS backend is installed');

done_testing;
