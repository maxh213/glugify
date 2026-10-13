-module(glugify_ffi).
-export([github_clean/1]).

github_clean(Text) ->
    Stripped = re:replace(
        Text,
        <<"[^\\p{L}\\p{M}\\p{Nd}\\p{Nl}\\p{Pc}\\x{24B6}-\\x{24E9}\\x{1F130}-\\x{1F149}\\x{1F150}-\\x{1F169}\\x{1F170}-\\x{1F189} -]"/utf8>>,
        <<"">>,
        [global, unicode, {return, binary}]
    ),
    binary:replace(Stripped, <<" ">>, <<"-">>, [global]).
