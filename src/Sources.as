#if MP4
// User-selected folders are read-only. Destinations always come from MP4.
[Setting name="Turbo installation folder (empty for automatic detection)"]
string customGame = "";
[Setting name="Verified loose GameData source (optional)"]
string customData = "";

const string packName = "TMTurbo.Title.Pack.Gbx";
const uint packBytes = 854255176;
const uint sliceBytes = 4194304;
array<string> packHashes;
array<string> candidates;
string gameRoot, opRoot, homePath, looseRoot, destRoot, titleDest, receipt;

class Entry {
    string path, from, digest, source;
    uint bytes, offset;
    uint bundleOffset = 0;
    bool needed = false;
    int inputId = -1;
    uint convertedBytes = 0;
    string convertedDigest, ops;
    bool useRule = false;
    uint oldSize = 0;
    string oldHash;
    bool upgrade = false;
}
// The original Stadium ground foliage is a triangle mesh. Its former
// Canyon sprite shader expects billboard vertices. The Turbo air palm uses
// MP4's Lagoon atlas, with the leaf patch at (u/2, (v+1)/2).
string PalmRoute(Entry@ r) {
    if (r.path=="Stadium/Media/Solid/DecoPalm/GrassBaseA.Solid.Gbx") return "c0,29|u3|c33,89|sLagoon|u1|sMedia|u1|sMaterial|u0|c122,89|sTransparentsLightThrough.Material.Gbx|c238,8|u9|c250,61892|p62142,6757|c116198,259822|p376020,3767|c406156,213760";
    if (r.path=="Stadium/Media/Solid/DecoPalm/GrassBaseB.Solid.Gbx") return "c0,29|u3|c33,89|sLagoon|u1|sMedia|u1|sMaterial|u0|c122,89|sTransparentsLightThrough.Material.Gbx|c238,8|u9|c250,55900|p56150,6169|c105502,236710|p342212,3437|c369708,199120";
    if (r.path=="Stadium/Media/Solid/DecoPalm/GrassBaseC.Solid.Gbx") return "c0,29|u3|c33,89|sLagoon|u1|sMedia|u1|sMaterial|u0|c122,89|sTransparentsLightThrough.Material.Gbx|c238,8|u9|c250,57418|p57668,6321|c108236,242374|p350610,3489|c378522,201142";
    return "";
}
void PalmRecord(uint index, uint bytes, const string &in hash) {
    Entry@ r=entries[index];
    if (PalmRoute(r)=="" || r.bytes!=r.convertedBytes || r.digest!=r.convertedDigest) throw("Palm recipe mismatch.");
    r.oldSize=r.bytes;
    r.oldHash=r.digest;
    r.bytes=bytes;
    r.digest=hash;
}
void UpgradeRecords() {
    PalmRecord(1079,619973,"540ea69fadec3e204d144d8b73a04250bf6d6580686b937a4a897f259da9376f");
    PalmRecord(1080,568885,"e63c76bc7c374eec7633f7dc598de9721d3eb9f99fe5f8ffa54ff5fee5dc19f9");
    PalmRecord(1081,579721,"ca1ca896e724c45ff11d742680e469fe02f2a2dbac4b69af517fb044510f3b5b");
    entries[1090].oldSize=21020; entries[1090].oldHash="3fe54a8550e456807e52f42ae535a7e7a28def88a3160733b525d2d4a89d8625";
    entries[1088].oldSize=25141; entries[1088].oldHash="c1443b7d7fb4020c46f0f981ecab85d04ca3cf91ac81f14eafe8da92af8e2b87";
    entries[1092].oldSize=19826; entries[1092].oldHash="788a2cd84ae85a496616501ab3b561fa7526b6ff1bf942fd128d9d96f5cb3f44";
    entries[1091].oldSize=114092; entries[1091].oldHash="0bd6d4a5b9e4d7dfa07b69b92c75055d6a1533723ff48d79a063818de4ebddaa";
    entries[627].oldSize=789701; entries[627].oldHash="b45f99935824842c63af5e6a501a9cc59c115e81def60e816b4362e79d9255e1";
    entries[640].oldSize=599580; entries[640].oldHash="ba893ea70803b607ccf103424729519dbf443a40d591d4339f129978288026d5";
    entries[643].oldSize=612524; entries[643].oldHash="3323b2dd9912ee1d398984909e67a09135d272474e07ae30da4b108ad9fd671b";
    entries[646].oldSize=89144; entries[646].oldHash="45af1499d9e9c541d512cd8c724656e3cf5415281c0f03794a921a92e135a921";
    entries[647].oldSize=8881; entries[647].oldHash="078201ab878ed44c20b59a7c0bad246b36d9438d2109926a81e578a981649d34";
    entries[651].oldSize=667863; entries[651].oldHash="1b2451ce3100b5bd1de128383a944a1e2e456b16c03a35b7ceff3455c7ca073d";
    entries[655].oldSize=930316; entries[655].oldHash="4546bd65e81fb090a5d3a3b4f3cd7869fa8935e1d33244efac16f3d89ee08498";
    entries[657].oldSize=56390; entries[657].oldHash="354f410ae763b67f7e641d5caa36362657e1a02d3afcb5214d26caa2c87534e3";
    entries[658].oldSize=40770; entries[658].oldHash="e7fcbc8bd2314bf8c5e80827711927d2c7e564774b2ae9550f7990c723cb26b6";
    entries[660].oldSize=721089; entries[660].oldHash="c7e09a5b72b863d724b49b2b6acafdae4c90d606fdefdff248ddebfa1a2ba151";
    entries[665].oldSize=297872; entries[665].oldHash="cb55ea77247a61bdee2cbf49807709e51d63329e66040cda6007db8aa7b193bd";
    entries[666].oldSize=334906; entries[666].oldHash="d70e576a5dde1260dc0164f609b9efed414401805887eb962b00396f0c1d64e0";
    entries[674].oldSize=7107; entries[674].oldHash="3da9f66c6217d4e3d3575d508b745323a1d3eb39d0716a0826289ba2d149130a";
    entries[675].oldSize=6181; entries[675].oldHash="b01b4f3077f9cea4e94917f75cbd9d46b6d4de97c17e399439a8132e881a6105";
    entries[677].oldSize=1086494; entries[677].oldHash="17d514c271756ba2cae91b6e05e133f9ee00d79e70c073eefc6370e7995a432b";
    entries[679].oldSize=805; entries[679].oldHash="6e9853686a1c09efee5c3684ced094163fdc46f87b544164686425075ce17fd2";
    entries[681].oldSize=796804; entries[681].oldHash="947709062402515fd7c93b1ec1aa2b9625e62fbd804722152a285338f13bac81";
    entries[683].oldSize=813; entries[683].oldHash="693eb7277fbe30fa8a59f8397625a91ecd00d8a13accbc05341f43e6470e6543";
    entries[685].oldSize=184044; entries[685].oldHash="09302a48110093a616753f4c8dc6469a04b24f65ebfc69a8bd3a034646965b72";
    entries[688].oldSize=50767; entries[688].oldHash="380f8a8a6df9ac9612f6b091af162a91e15ab2298c3bd341749098a0903751dd";
    entries[696].oldSize=170318; entries[696].oldHash="fae77310cfdd042be7bde47bb5f0a885913f1b00684fda4910bd3491c981f614";
    entries[698].oldSize=887130; entries[698].oldHash="17d4837db232f5f836b989bbc07411d570397a7eaf184047ab712a68c70e9f37";
    entries[701].oldSize=803210; entries[701].oldHash="df5d620fad8594e97c3638b6b0a21f54dd7678afd9e8d61e2dcd129e05bd93d6";
    entries[703].oldSize=2411; entries[703].oldHash="34e50732b96fa9400f0eecc0e4ec6d4c30a5f77fd92c52b75b38fa11cfa51719";
    entries[705].oldSize=19340; entries[705].oldHash="0684018e5087a1af0ec0327aa353e980d5964fa7c6fb5365f09cfcda6fe1f5cf";
    entries[706].oldSize=57132; entries[706].oldHash="2e5e7a2d96f6e7b213ca1640984a21e649a82744ba1b34ec64d53767d2dbd3fc";
    entries[708].oldSize=798642; entries[708].oldHash="2b7eaf4d5bb9fd358a886d55d2696bd781b2d4759c551fc799a5c7b6945bbbf7";
    entries[710].oldSize=812; entries[710].oldHash="ce9394c89727db733c4e64a7e9bde5656695331a94379c52169267484b941b41";
    entries[717].oldSize=115124; entries[717].oldHash="9a8d44147ca2bc3c9a30abd4b8b603320947f7c8c2e11621e928414e9046a8b8";
    entries[720].oldSize=1566; entries[720].oldHash="5b479fe4785676e8c2592f44c803051cdbbb7be4feffd9ae0e3cbc5260a943ec";
    entries[722].oldSize=777134; entries[722].oldHash="65b8d192664525863931bedb5c667583c7ccd998f2fb9efcce7953f2c4516016";
    entries[726].oldSize=170318; entries[726].oldHash="f064f01520eb49dc3c9f38aa6f463726306a59dfef9481d2685708831f04e04b";
    entries[732].oldSize=783238; entries[732].oldHash="123f9d06cd37a7a2373b26543614d37488915f15a813f741ee2c76a85a3a724d";
    entries[736].oldSize=283228; entries[736].oldHash="8839567fd113c9972ee901532ce274d892c563977b02fdb6a03cf3d084faf413";
    entries[738].oldSize=664522; entries[738].oldHash="64cb628d10e2dd36a5a63617625369053d2ad846367142d108afa6473959a7a4";
    entries[743].oldSize=961987; entries[743].oldHash="7b3da146090d710fee0d96376915bfac0941e5ab2c242d5b7eab0f02692f2133";
    entries[748].oldSize=610256; entries[748].oldHash="5b398ffc526b35319720280f1a23469a1d48b8de60190509a3686bef31471b50";
    entries[752].oldSize=49812; entries[752].oldHash="c5100082b894754f9d2d00482704b08bc5f042b6630c8050631be9494fb8edc3";
    entries[757].oldSize=51585; entries[757].oldHash="ea900b7ad18b87c535fc2eff5ac5c4c4bead6c7fcd30171286a2b0f6c7105593";
    entries[759].oldSize=41194; entries[759].oldHash="457e5b0eec1fe3a4f487c24f98474049e93605dfd0d22dcfb7d473062abf0588";
    entries[761].oldSize=719047; entries[761].oldHash="b1eb75912faf67100702e60f4f19ed1a21600355a0f585c32aea0bbe3e0e1d82";
    entries[765].oldSize=1132484; entries[765].oldHash="3af6444f7f93e145928f67d7230821170ac414d539af2a2697f796c502096b6e";
    entries[767].oldSize=809; entries[767].oldHash="8abab2862e26e46266ff59bba9bf36a38ce4bd8cb17c05efbe25329221199f7d";
    entries[769].oldSize=283072; entries[769].oldHash="6dc466232e0a4a7151cb4342045090e6f4b1d80db7b7f9594262bf741bf3a4d1";
    entries[771].oldSize=21359; entries[771].oldHash="2c513fbfc9c07c79a2f5555f8e32cf459f98be4b9a465486f36a760631884119";
    entries[772].oldSize=78788; entries[772].oldHash="9363c87775c8d275bb93775f3d8b89c5842f811213aaa0f9b88e4115f0267278";
    entries[774].oldSize=882727; entries[774].oldHash="7415978e55593085717cb1d9de7ba8402948b40498cc373a974b443000fb40e0";
    entries[777].oldSize=865831; entries[777].oldHash="66b87ca1a39af0a15c74c113aa09e8cc43aa4e80f98dc166d0ae8f6e8bfcbe8e";
    entries[779].oldSize=610244; entries[779].oldHash="9cf318daf4c8fd003713985e705aae502da948df0a156f5d6619ba2d96b2e02b";
    entries[788].oldSize=7107; entries[788].oldHash="258db8a21e392360ca48178c997ee08062ac964a1d32f964be3dd361e3c96288";
    entries[789].oldSize=6181; entries[789].oldHash="55fc71cff41c8e0775874142716e02920104481f3564c313ab82bbe11209cd6a";
    entries[791].oldSize=1401140; entries[791].oldHash="1ac69008bc01fa4adb568e5e90850e4b813aa4804c212d3a4b45091f65249e34";
    entries[793].oldSize=811; entries[793].oldHash="9f98579bc3de9838f5684c2a6a7fac61d93ba6c5aadb1fc467c90f92a32ef836";
    entries[795].oldSize=433109; entries[795].oldHash="90e58839895571c92f9934b364cd8c38ec4f5ae8dea14e3cb0c078ea1ae621aa";
    entries[797].oldSize=99317; entries[797].oldHash="11a9cafba5c33e45d44de7209cf93d1b33e6de9a6eedff9cf145edfe509a43db";
    entries[799].oldSize=164916; entries[799].oldHash="a7aac24b121c10e74e5f403e148a6df3b1e1ca938761ec6e58b846435bef2aac";
    entries[800].oldSize=81144; entries[800].oldHash="04cfe1388a74d994417ee867d59fac3ea6ca296411d56057cf5556127ba129d8";
    entries[803].oldSize=73602; entries[803].oldHash="8105564cdc0957aa707438372dc9c90ec3c27c495a8fd9141db9099b9a71d2be";
    entries[804].oldSize=18252; entries[804].oldHash="de9ac1167f3da881124895ea1bb6b25d11d12ab99cd2be558d5b0dd0e157840d";
    entries[806].oldSize=73602; entries[806].oldHash="979ad05987dbee2647a446fdea4e1602de2a7ba6ce8bad98ef000377a6a88021";
    entries[807].oldSize=19664; entries[807].oldHash="706537417e173c3e6cd3c5d67192ccfcfe4f222022b6acacb955f6d3429439ba";
    entries[809].oldSize=103624; entries[809].oldHash="89ea4db4a7b7e2ed35f9224ad3e5cf954c2b7a8fb7270c0bcb7ed1444ebef182";
    entries[812].oldSize=56772; entries[812].oldHash="5e879be5f15044c452fc7a80165df25535587aa21d327ea377d93f464d0a9a0d";
    entries[814].oldSize=58349; entries[814].oldHash="3a9e8b4465a54891e15419d1c216528e873117fed16eee35f851b8ac7374f222";
    entries[816].oldSize=2110; entries[816].oldHash="fe3d8c56a4146c90f4f8e29756a4567c2111e7b8af3f1c37ca4d881297641d17";
    entries[818].oldSize=49812; entries[818].oldHash="e7d0a30daddb2b6d4482bcd039c83db3e1416fb09674b155f71a0a3288eea94c";
    entries[824].oldSize=870766; entries[824].oldHash="ddc0a043740addadd7c0280387776530486a9e176d9008a9a1c28fa0c041546c";
    entries[827].oldSize=765062; entries[827].oldHash="40723efaa2b745c3029071ddb16cda230d52bc230b4c87f29422843984c6eb37";
    entries[829].oldSize=49327; entries[829].oldHash="d46a672141ea5eac8d29d3b4e6f0ff2b07b847163e1e89bc298165f925c7e91c";
    entries[831].oldSize=1132480; entries[831].oldHash="cdccaeddc233a01122479beea53e223115903408ecb83258bc25ddc06f43cf19";
    entries[833].oldSize=810; entries[833].oldHash="4c921f5b34bc72eeee4fc2d8bd7ad4ad3220c7e376d212c0f49b0711c73c0214";
    entries[835].oldSize=284284; entries[835].oldHash="25ed3b4d2477c36841a7642373f1983dd8ac711738a382498d5b39b0b380ef9d";
    entries[837].oldSize=283228; entries[837].oldHash="739a3bcd2713e0d2bf0b694d058b91149e6eccddd545ffc061d2c5cedffae29f";
    entries[839].oldSize=328746; entries[839].oldHash="96560b20d0bd14d750990959646f5534a2369bd5e9ef03ab7e6cde8203732132";
    entries[841].oldSize=99317; entries[841].oldHash="c9ca984eced39b1517363e348ff96a99d12f815069aa44cdc0cae805c564ff99";
    entries[843].oldSize=685538; entries[843].oldHash="d2f8975b68afd1b43c7cac82db56dc6673d273d6a73fb59c95626b2838596169";
    entries[847].oldSize=4949; entries[847].oldHash="21bf8fbbdcd1005ef852f7c0841da959fc4075e51a094489a6f9848d7ad2af22";
    entries[849].oldSize=31036; entries[849].oldHash="759b773715c207013dad459e7752481560f8998bceb4a976cebfa7796cc57faa";
    entries[851].oldSize=666206; entries[851].oldHash="934f8c05f27646efcc5af8fb2fe2056e2c7f34c08401f90ed39e7a176fe49b2c";
    entries[855].oldSize=904804; entries[855].oldHash="d97d5c7b77e376c41437711a410e445e6de08e7022f71dd96d564a0352cfdf6c";
    entries[859].oldSize=50767; entries[859].oldHash="adcd79de34ee926b82fac35c4c9f9fee98936e246443b17f82ecf81ae4e7fcf7";
    entries[861].oldSize=115124; entries[861].oldHash="bc0dba2eae347929826e7383be5ae073239469961aabf24c054f7834622ada80";
    entries[864].oldSize=59664; entries[864].oldHash="6ffa2686b30271a8d719ce5bcc3297a284a330429fa06e59505611ade5d69f2b";
    entries[865].oldSize=58349; entries[865].oldHash="c92cfce980739562d3eab9a83eeb7ffb6b16e428f29e20fae1ee32cc37d18854";
    entries[867].oldSize=272101; entries[867].oldHash="087af7a25cc2506f7673202aae80c8bc88805ba596b390aecc9cb07e71de7fd7";
    entries[868].oldSize=306493; entries[868].oldHash="e1e626c762e1ee5da946a72290e1bf345aa5541992de0bff9a2ec4a4e6094205";
    entries[872].oldSize=51585; entries[872].oldHash="ed9f0804a84815d06ba9c3c7e5fc886dc3cd25da06b99af59b4f22053ba7f42e";
    entries[873].oldSize=41194; entries[873].oldHash="9ab054074a71b14de7ca25ebff128c44b1122792816496f0588c953cd40cffb9";
    entries[877].oldSize=917235; entries[877].oldHash="5147a5268c9b72f6c36682dbd5a2e69b47553c303aa457cfa082ac051184b722";
    entries[881].oldSize=37119; entries[881].oldHash="ef3bf787d4cfec31dbcb7a7129842da89d5b87463538cc9bd86c83e3c00f89aa";
    entries[884].oldSize=913195; entries[884].oldHash="b04f1d15dc10e4a6b634c8172e420f1497358d12631b3e3f81defd7fd98bed39";
    entries[886].oldSize=183155; entries[886].oldHash="e066706b9994e95455b6ffd7f353fcf6e4b38f63ee659efbfcc293b817c707a0";
    entries[895].oldSize=1120242; entries[895].oldHash="05e29d3ec6cb4899752ba0dabebbdf0c592169a0953d8afb1956bdb8a2d85825";
    entries[897].oldSize=809; entries[897].oldHash="7955897b15e503eb33d10bc4a01af0390faef09af3d03d510ca30847fa82761e";
    entries[899].oldSize=932264; entries[899].oldHash="3bddc1d8eaf9fb7f3c9efe15c26d1650f2f44412c502046e3ef69c499941c48e";
    entries[903].oldSize=932372; entries[903].oldHash="5290ebf88837141dfb34721c936625cfc2abc77124f86e0d4b54b34b390f3976";
    entries[907].oldSize=73602; entries[907].oldHash="10badda2b4424c69ad01ec2ebf7adda6eaf4b5635e5e8b9b5536556b3a687145";
    entries[908].oldSize=19424; entries[908].oldHash="b14cb987981fbb576cd738c44d283ed6ac2069f0a873b674963e1186d3e4c632";
    entries[910].oldSize=928718; entries[910].oldHash="4f9571b9480032f05de3a0f1d4e133c7d0214bd04538d4e8eddf604e46ee3177";
    entries[913].oldSize=871656; entries[913].oldHash="6ce9cd1e7311d81896a0b150208b12719b022f0c53ce5bc8aeef063335908a7f";
    entries[915].oldSize=928830; entries[915].oldHash="dd49b70863c9d5a91bad8072cd3a4593e3f6ba93c76370f116e712120275e2e9";
    entries[918].oldSize=871668; entries[918].oldHash="e77ea96cb96bed52d4a83f7b16e02b6b0b2c3133deeb6e547af33bc86b3c6479";
    entries[920].oldSize=78672; entries[920].oldHash="185a987d604fb393efc171109fc39f5359c2c0ce1ff7cb19a4ccd7cc1b3708e3";
    entries[921].oldSize=65768; entries[921].oldHash="667ea1738c41a2e7b2f59662cb7d6f04f790beee9696dc0b2c59f2e65447d23b";
    entries[927].oldSize=89144; entries[927].oldHash="4ee713e69e41acd791cc23ae78ce501ddbf7b50a694fc767c7d91d1de53d08cf";
    entries[928].oldSize=8881; entries[928].oldHash="5284c17daea12e044d32a7b4134d7420329350ddd1e2536023ec7eda839a247e";
    entries[930].oldSize=769549; entries[930].oldHash="940c991b1dbf426ca92a8d1c096a8346d66541754f8fcef297b7733edc7eb048";
    entries[933].oldSize=676684; entries[933].oldHash="3c95b19ba16a07dd895105e7cb7dbf3c69d7a781524fa67784da0414917bfff9";
    entries[935].oldSize=51585; entries[935].oldHash="d84db56d6371a3e89428b0412a080ce6a23066c59da8b071f306d1b1b970dbae";
    entries[936].oldSize=41194; entries[936].oldHash="de7cf767d684843ac82fcdea0341b2ee262781f1cd9f7064d979beb630ed85df";
    entries[938].oldSize=311813; entries[938].oldHash="c89a0d5f22adf65da4a15456bf7a3a7fbbb50df041b3b1556d709553b21b662b";
    entries[942].oldSize=56712; entries[942].oldHash="24fd7a5e6951a6c18086f997ed2b7d5de87639bb9b62d78e2347038872e12878";
    entries[945].oldSize=149871; entries[945].oldHash="b437f0beee0c679ff29415fb4728cd55c7f009a90269cc0aa2b7c893ca620a27";
    entries[956].oldSize=1120242; entries[956].oldHash="8dffd49ab20506182b053bfa9557abcb31edcfc98c89fe9bd5837d2e1afcb9ff";
    entries[958].oldSize=807; entries[958].oldHash="095e0ccc399f42638f1a9eb108652a65b763ce03ceba83e702c07c6bdde19a4f";
    entries[960].oldSize=1401072; entries[960].oldHash="51125a220ef48eee7f3678b6befe1a1e855261b7fd58fbe2b5e02c145eac6fa7";
    entries[962].oldSize=811; entries[962].oldHash="3f18913b762cae2b47f3d7304ff5133a4dc55a1c62d9bed0a17dddb62ab82cd7";
    entries[964].oldSize=283228; entries[964].oldHash="3d0e513fc6312c33bd7316c7688807aa3ae48d0c9cf9746da0c3a2a83c1fd46a";
    entries[966].oldSize=99277; entries[966].oldHash="f019b5504d8c012ecc5d5edacf6f2573f50fa2a7c403b3e991703e2722c97f39";
    entries[968].oldSize=4949; entries[968].oldHash="21bf8fbbdcd1005ef852f7c0841da959fc4075e51a094489a6f9848d7ad2af22";
    entries[970].oldSize=31036; entries[970].oldHash="759b773715c207013dad459e7752481560f8998bceb4a976cebfa7796cc57faa";
    entries[972].oldSize=99277; entries[972].oldHash="528a50263f7c49e5a4963e706f2d63002ab371a49a601c169e25648295f051cd";
    entries[974].oldSize=685682; entries[974].oldHash="e91c30fdbd2b6badf1108fc67c87d2b6fc6a8589e8d7ffe46f5f3f7f4f0b9f4b";
    entries[979].oldSize=103624; entries[979].oldHash="5678a7ebe3fd54c061e0a93c064e6ffdb5838251fb901a006334e31fdacb0901";
    entries[982].oldSize=1007669; entries[982].oldHash="d8ca4a1d7dfeac308d692e828ede6f1b4ce04db7e0d6e639200c9282df62983f";
    entries[986].oldSize=6782; entries[986].oldHash="682c1046c3cb68d1f6735dcdd2f7bbd8971d69a30c1a2a79d842360d2554ed30";
    entries[987].oldSize=5298; entries[987].oldHash="0d25f60e3abc5dd66f627e939e268c389c8714f53b29ea06cd53d5486021f6ed";
    entries[989].oldSize=60416; entries[989].oldHash="f95b0cf2b1b2bcfa0717dd93ddd0eb2f040732ef8812663a357f7c2c759d8e99";
    entries[997].oldSize=3226; entries[997].oldHash="43155091a3e489317fa65073c03ef5cb4f4a0a1ac9634a849c03bf6e6568b2f3";
    entries[999].oldSize=60416; entries[999].oldHash="ac5cb055ce42f0222af597b89173205752c5ad6f043540183647ba9073ee1ce7";
    entries[1000].oldSize=3226; entries[1000].oldHash="d6e2082af86287a559c83224d364db17034f0b47368cb0a703c0658190718bd5";
    entries[1002].oldSize=891090; entries[1002].oldHash="decec5c9a0c722ea5c531cbe944a4d4970e6da44c349559beabbb42d9946ceaa";
    entries[1006].oldSize=30821; entries[1006].oldHash="9a17f7eae2493a00c7b3784798648b6b0c219b0830caa3747b104d8e48e393f6";
    entries[1008].oldSize=532851; entries[1008].oldHash="d942bc8a5987dc4a6fd01147916d0cba7bd2228be716be11ab9ce427f91e7f45";
    entries[1015].oldSize=24783; entries[1015].oldHash="bbc36e9652f14c8cdc2cfee5f19a765cfdbb2e109b9e3d700d3f0097493e2f5d";
    entries[1016].oldSize=706564; entries[1016].oldHash="1c8b335a78e67254a1d8b6f54682d160625d39427d8a880fd3c5ace38c2c0494";
    entries[1019].oldSize=24793; entries[1019].oldHash="2f4d6dc746a49301d265a36378e2048dc81aae441f527b8d686660a351c80299";
    entries[1020].oldSize=706500; entries[1020].oldHash="83a89850ca5c647391d12a03f571f87af04da28cddf82efbbec8f114a605aba0";
    entries[1023].oldSize=21034; entries[1023].oldHash="f6c63a5aacf74e88f0555e1e3302f030d98098e53b76987f89396a3a8a4614f0";
    entries[1024].oldSize=113878; entries[1024].oldHash="1314ee95f3fc1b6765f5a8ac53598406f73cfb9a04bb5bfb9f9c76a62d0db9b9";
    entries[1025].oldSize=21052; entries[1025].oldHash="950fe0d3cf844f63ace7c1d7f74b4f816f9ab72bcc94317d23d1b9e7cd33a1b2";
    entries[1026].oldSize=113878; entries[1026].oldHash="cc5f5e1c3c13032ac93e731cb9c6c53b3a7cece73cbb257bbe5d9585342730a0";
    entries[1027].oldSize=21279; entries[1027].oldHash="004bbba7da6ce0ccb4da18bdd2dc64a9bcf81da0d7d1116350422d6e2a99691b";
    entries[1028].oldSize=711404; entries[1028].oldHash="4d9bbada5aec36bcae56efb224e2d696d01b5229e792d95486a161bfb8e61a36";
    entries[1031].oldSize=21286; entries[1031].oldHash="261ac16fbfb43eca4c3803e911a0da05eb7ebc19491948d71cc9e821f5b3dca6";
    entries[1032].oldSize=711644; entries[1032].oldHash="09ac3068a2c2ca82831d776d1865e58a4550156035576482d0443b25d0363026";
    entries[1035].oldSize=24447; entries[1035].oldHash="432daa7b7cb3b4568b31bb4b144a2130d549200a514c2f32d0668b8dfb46d62a";
    entries[1036].oldSize=571877; entries[1036].oldHash="d8ebf3df83a23b2e2abec33554443a4bce4d72ec0ab3f5a665c59c57e0e7a51e";
    entries[1037].oldSize=24595; entries[1037].oldHash="1876631a7d0c3a30b67988dfd85a96dc5b49ae792f26099f67f2a0e4ea5033f2";
    entries[1038].oldSize=757888; entries[1038].oldHash="7bda4f8b25749e36b7bcfc65ccda068d0f327604a68fbf748688d92a8d149450";
    entries[1041].oldSize=21035; entries[1041].oldHash="204c86bc6cb75aa1f129fbd75dd1121cd842cba9827ac4ab3cf783d963024127";
    entries[1042].oldSize=625260; entries[1042].oldHash="65e81172a4efb2368f655dc972b1fe5fd7dbe9cb30088ccea1590e16098a919e";
    entries[1043].oldSize=20840; entries[1043].oldHash="91663cb5282e6d7e12a944e2e31b9e2d44880b9eaae624083d46f3cbab5641ab";
    entries[1044].oldSize=1152201; entries[1044].oldHash="9225e96631611dc4cf107aa07140ca2deb89b43fa3125645f6f2a84871526b08";
    entries[1047].oldSize=20985; entries[1047].oldHash="0acdb55072fc7f848e092ff65479e1140997dd3d55ae949e4cbc8840fab9493b";
    entries[1048].oldSize=755268; entries[1048].oldHash="c54509817829b16f2f8924a5be07779ee0fbf909841999be8235824f6d2ed118";
    entries[1051].oldSize=20859; entries[1051].oldHash="dbddf2e62de1af0f8bdf7feb8fcefd369e343d3842d5bde38d4437dd7256f37c";
    entries[1052].oldSize=1085353; entries[1052].oldHash="602653da9ea96d69c0142d727f48597acae07ef95f23fcf319790c6dbf01c08c";
    entries[1055].oldSize=20847; entries[1055].oldHash="7fef0704b074e8d86230e3beb842d7fd790361d22722eb911ce6f369b580fc17";
    entries[1056].oldSize=1231825; entries[1056].oldHash="a5fa64325d478ee3669237d9da80b8a66c8986b55eb935de673d11e4aa7e137e";
    entries[1059].oldSize=20866; entries[1059].oldHash="613acb5e0c36cae1f30608a37a11365b7d1ddacdc1ff9c46091be6ddedc7717b";
    entries[1060].oldSize=1353991; entries[1060].oldHash="7e80a5e3b876112a2e5fc9fc5e626b66dcd6eb920f6fbf20787834e92af92fea";
    entries[1063].oldSize=21053; entries[1063].oldHash="05d8ff015e74123fcb7dc4496831c59f3feec95c85001610a99691720267db94";
    entries[1064].oldSize=625260; entries[1064].oldHash="12b8e9e62e0d90020dba472fe110c7fed895076a19776332e3e223c67e4d1059";
    entries[1065].oldSize=24438; entries[1065].oldHash="851124ffd8518fd0b9e3b8ec52cc56b51adf51abce9308b8762fb014719bacd8";
    entries[1066].oldSize=612025; entries[1066].oldHash="83a7f7062322c9ca51b5e5a99e9590b797f48d5a4715e8e3f4924c1adcdddfa3";
    entries[1067].oldSize=23341; entries[1067].oldHash="da7e75c8c75b30d003b2166b4efbf16d1d7e869e1f27bad203b81db9ebae0fe9";
    entries[1071].oldSize=23366; entries[1071].oldHash="521099b62655447514bcd6f7fb47d9decd5969cf34344231ea639d80cfa25b5a";
    entries[1075].oldSize=24384; entries[1075].oldHash="8dd8a171cee4bcfbe45f6bd347cd5dca930d072811cf6c3d19dfb762320ad057";
    entries[1078].oldSize=24018; entries[1078].oldHash="ea52ecbbeb0c91e97b2756358a94d4d105051c72159c9b7e93240bc6318f56da";
    entries[1083].oldSize=23147; entries[1083].oldHash="482fea426aaaf9e9481edb904e5c026f64928424abbb008569c65823e6657769";
    entries[1086].oldSize=30876; entries[1086].oldHash="940dc7dadd6bb19338bd1e53908868aec935b1cadc6a68cc7507ebff75f9fe1c";
    entries[1087].oldSize=30876; entries[1087].oldHash="ee378b2a2692be241a545bfa67d3e02682e5728ccdadbcbda40e5f85215fd599";
    entries[1089].oldSize=25141; entries[1089].oldHash="bc744c8a9507270920680f62c265211b80e0cd8b25ab74a67a41dc8bee90775d";
}
bool IsPrior(const string &in path, Entry@ r) {
    return r.oldSize>0 && Sized(path,r.oldSize) && Fingerprint(ReadPart(path,0,r.oldSize),r.oldSize)==r.oldHash;
}
array<Entry@> entries;
void Resource(const string &in path, const string &in from, uint size, const string &in digest, uint offset) {
    Entry@ r = Entry();
    r.path = path;
    r.from = from;
    r.bytes = size;
    r.digest = digest;
    r.offset = offset;
    entries.InsertLast(r);
}
string Folder(const string &in input) {
    string p = input.Trim().Replace("\\", "/");
    if (p.Length < 3 || p.SubStr(1,2) != ":/" || p.Contains("..") || p.Contains("\"")) return "";
    return p.EndsWith("/") ? p : p + "/";
}
bool Sized(const string &in path, uint size) {
    if (!IO::FileExists(path)) return false;
    IO::File handle(path,IO::FileMode::Read);
    bool match=handle.Size()==size;
    handle.Close();
    return match;
}
string ReadText(const string &in path) {
    if (!IO::FileExists(path) || IO::FileSize(path) > 1048576) return "";
    IO::File f(path, IO::FileMode::Read);
    string data = f.ReadToEnd();
    f.Close();
    return data;
}
// Probe directory entries only. Opening a second store's executable or title
// during discovery can stall the game past Openplanet's one-second budget.
bool Listed(const string &in dir, const string &in leaf) {
    if (!IO::FolderExists(dir)) return false;
    auto files = IO::IndexFolder(dir,false);
    for (uint i=0; i<files.Length; i++) {
        string name=files[i].Replace("\\","/");
        if (name.SubStr(name.LastIndexOf("/")+1).ToLower()==leaf.ToLower()) return true;
    }
    return false;
}
void Candidate(const string &in path) {
    string root = Folder(path);
    if (root == "") return;
    for (uint i=0; i<candidates.Length; i++) if (candidates[i].ToLower()==root.ToLower()) return;
    PauseWork();
    if (!Listed(root,"TrackmaniaTurbo.exe")) return;
    PauseWork();
    if (!Listed(root+"Packs/",packName)) return;
    candidates.InsertLast(root);
}
void SteamLibrary(const string &in path) {
    string root = Folder(path);
    if (root == "") return;
    PauseWork();
    string apps = root+"steamapps/";
    auto lines = ReadText(apps+"appmanifest_375900.acf").Split("\n");
    for (uint i=0; i<lines.Length; i++) {
        auto pair = lines[i].Split("\"");
        if (pair.Length >= 4 && pair[1]=="installdir" && !pair[3].Contains("/") && !pair[3].Contains("\\"))
            Candidate(apps+"common/"+pair[3]);
    }
    Candidate(apps+"common/Trackmania Turbo");
}
void Steam(const string &in path) {
    SteamLibrary(path);
    auto lines = ReadText(path+"steamapps/libraryfolders.vdf").Split("\n");
    for (uint i=0; i<lines.Length; i++) {
        auto pair = lines[i].Split("\"");
        if (pair.Length >= 4 && pair[1]=="path") SteamLibrary(pair[3].Replace("\\\\","/"));
    }
}
void Locate() {
    candidates.Resize(0);
    gameRoot = "";
    string app = Folder(IO::FromAppFolder(""));
    string user = Folder(IO::FromUserGameFolder(""));
    opRoot = Folder(IO::FromDataFolder(""));
    if (app=="" || user=="" || opRoot=="" || !IO::FileExists(app+"ManiaPlanet.exe") ||
        !IO::FolderExists(user+"Packs") || entries.Length!=1287 || packHashes.Length!=204)
        throw("MP4 application, user Packs folder or plugin catalog unavailable.");
    homePath = opRoot.SubStr(0,opRoot.Length-1);
    homePath = homePath.SubStr(0,homePath.LastIndexOf("/")+1);
    looseRoot = Folder(customData);
    destRoot = app+"GameData/";
    titleDest = user+"Packs/"+packName;
    receipt = IO::FromStorageFolder("created-v2-"+Crypto::Sha256((destRoot+"|"+titleDest).ToLower())+".txt");
    if (customGame.Trim() != "") {
        Candidate(customGame);
    } else {
        int library = app.ToLower().IndexOf("/steamapps/common/");
        if (library > 0) Steam(app.SubStr(0,library+1));
        if (library<0 || app.SubStr(0,library+1).ToLower()!="c:/program files (x86)/steam/") Steam("C:/Program Files (x86)/Steam/");
        Steam("C:/Program Files/Steam/");
        Candidate("C:/Program Files (x86)/Ubisoft/Ubisoft Game Launcher/games/Trackmania Turbo");
        Candidate("C:/Program Files/Ubisoft/Ubisoft Game Launcher/games/Trackmania Turbo");
    }
}
// Hash Base64 ASCII to keep embedded zero bytes out of the string API.
string Fingerprint(MemoryBuffer@ buf, uint size) {
    if (buf is null || buf.GetSize()!=size) return "";
    buf.Seek(0);
    string value = Crypto::Sha256(buf.ReadToBase64(size)).ToLower();
    buf.Seek(0);
    return value;
}
MemoryBuffer@ ReadPart(const string &in path, uint off, uint size) {
    IO::File f(path, IO::FileMode::Read);
    f.SetPos(off);
    MemoryBuffer@ buf = f.Read(size);
    f.Close();
    return buf;
}
bool Same(const string &in path, Entry@ r) {
    return Sized(path,r.bytes) && Fingerprint(ReadPart(path,0,r.bytes),r.bytes)==r.digest;
}
bool MatchPart(const string &in path, Entry@ r) {
    if (!IO::FileExists(path)) return false;
    IO::File archive(path,IO::FileMode::Read);
    if (archive.Size()<r.offset+r.bytes) { archive.Close(); return false; }
    archive.SetPos(r.offset);
    MemoryBuffer@ part=archive.Read(r.bytes);
    archive.Close();
    return Fingerprint(part,r.bytes)==r.digest;
}
bool SelectSource(Entry@ r) {
    if (r.upgrade && PalmRoute(r)!="") {
        r.source=destRoot+r.path;
        return IsPrior(r.source,r);
    }
    if (r.offset!=0) {
        r.source = gameRoot+"Packs/"+r.from;
        return MatchPart(r.source,r);
    }
    if (looseRoot != "" && Same(looseRoot+r.path,r)) {
        r.source = looseRoot+r.path;
        return true;
    }
    if (r.from!="") {
        if (looseRoot!="" && Same(looseRoot+r.from,r)) { r.source=looseRoot+r.from; return true; }
        r.source = gameRoot+"GameData/"+r.from;
        if (Same(r.source,r)) return true;
        string file=FindExisting(homePath+"OpenplanetTurbo/Extract/GameData/",r.from);
        if (file!="" && Same(file,r)) { r.source=file; return true; }
    }
    r.source = gameRoot+"GameData/"+r.path;
    if (Same(r.source,r)) return true;
    return SelectExport(r);
}
void Rule(uint i, int index, uint size, const string &in sha, const string &in instructions) {
    Entry@ r=entries[i];
    r.inputId=index;
    r.convertedBytes=size;
    r.convertedDigest=sha;
    r.ops=instructions;
}
bool InstalledMatch(const string &in path, Entry@ r) {
    if (Same(path,r)) return true;
    return PalmRoute(r)=="" && r.inputId>=0 && Sized(path,r.convertedBytes) &&
        Fingerprint(ReadPart(path,0,r.convertedBytes),r.convertedBytes)==r.convertedDigest;
}
// Copy ranges within the authenticated input prefix or serialize GBX integer and name fields.
MemoryBuffer@ RouteBytes(MemoryBuffer@ raw, uint targetSize, const string &in recipe) {
    if (recipe=="") return raw;
    MemoryBuffer@ result=MemoryBuffer(targetSize);
    result.Seek(0);
    auto steps=recipe.Split("|");
    for (uint i=0; i<steps.Length; i++) {
        string value=steps[i].SubStr(1);
        if (steps[i].StartsWith("c")) {
            auto fields=value.Split(",");
            uint pos=Text::ParseUInt(fields[0]);
            uint len=Text::ParseUInt(fields[1]);
            if (pos+len>raw.GetSize()) return null;
            raw.Seek(pos);
            result.WriteFromBuffer(raw,len);
        } else if (steps[i].StartsWith("p")) {
            // Only the two UV0 arrays in each pinned model. Preserve the
            // lightmap UVs, positions, bounds, indices and collision bytes.
            auto fields=value.Split(",");
            uint offset=Text::ParseUInt(fields[0]);
            uint count=Text::ParseUInt(fields[1]);
            if (count>7000 || offset+count*8>raw.GetSize()) return null;
            raw.Seek(offset);
            for (uint j=0;j<count;j++) {
                uint x=raw.ReadUInt32();
                uint y=raw.ReadUInt32();
                if (x<0x3a000000 || x>=0x3f800000 || y<0x3e800000 || y>=0x40000000) return null;
                // Positive normal binary32. Scale U by reducing its exponent.
                // Add the V atlas offset with round-to-nearest, ties-to-even.
                uint shift=y<0x3f000000 ? 2 : 1;
                uint baseV=y<0x3f800000 ? 0x3f000000 : 0x3f800000;
                uint bits=y & 0x007fffff;
                if (y<0x3f800000) bits+=0x00800000;
                uint rounded=(bits+((uint(1)<<(shift-1))-1)+((bits>>shift)&1))>>shift;
                result.Write(uint(x-0x00800000));
                result.Write(uint(baseV+rounded));
            }
        } else if (steps[i].StartsWith("u")) {
            result.Write(Text::ParseUInt(value));
        } else if (steps[i].StartsWith("s")) {
            result.Write(uint(value.Length));
            for (int k=0; k<value.Length; k++) result.Write(uint8(value[k]));
        } else return null;
    }
    result.Seek(0);
    return result;
}
MemoryBuffer@ BindPalm(Entry@ r, MemoryBuffer@ previous) {
    if (Fingerprint(previous,r.oldSize)!=r.oldHash) return null;
    MemoryBuffer@ revised=RouteBytes(previous,r.bytes,PalmRoute(r));
    if (Fingerprint(revised,r.bytes)!=r.digest) return null;
    return revised;
}
MemoryBuffer@ ReadyBytes(Entry@ r) {
    if (r.upgrade && PalmRoute(r)!="") return BindPalm(r,ReadPart(r.source,0,r.oldSize));
    if (!r.useRule) {
        uint pos=r.bundleOffset!=0 ? r.bundleOffset : r.offset;
        MemoryBuffer@ normal=ReadPart(r.source,pos,r.bytes);
        if (Fingerprint(normal,r.bytes)!=r.digest) return null;
        return normal;
    }
    NamedInput@ spec=inputs[r.inputId];
    MemoryBuffer@ raw=ReadPart(r.source,0,spec.take);
    if (Fingerprint(raw,spec.take)!=spec.digest) return null;
    MemoryBuffer@ result=RouteBytes(raw,r.convertedBytes,r.ops);
    if (PalmRoute(r)!="") return BindPalm(r,result);
    if (Fingerprint(result,r.convertedBytes)!=r.convertedDigest) return null;
    return result;
}
bool SelectExport(Entry@ r) {
    if (r.inputId<0) return false;
    NamedInput@ spec=inputs[r.inputId];
    string base=spec.host=="M" ? opRoot : homePath+"OpenplanetTurbo/";
    string root=base+"Extract/GameData/";
    string found=FindExisting(root,spec.path);
    if (found=="" && spec.host=="M" && job==2 && AtStations()) {
        RequestNamed(spec);
        found=FindExisting(root,spec.path);
    }
    if (found=="" && looseRoot!="") found=FindExisting(looseRoot,spec.path);
    if (found=="" && spec.host=="T") found=FindExisting(gameRoot+"GameData/",spec.path);
    if (found=="" || !Sized(found,spec.size)) return false;
    r.source=found;
    r.useRule=true;
    MemoryBuffer@ verified=ReadyBytes(r);
    return verified !is null;
}
#endif
