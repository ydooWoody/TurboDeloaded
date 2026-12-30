#if MP4
// Optional local practice. Only the game's campaign object supplies file names.
void ChoosePractice(CGameManiaPlanet@ app) {
    auto mgr = app.MenuManager.MenuCustom_CurrentManiaApp.DataFileMgr;
    if (mgr is null) return;
    auto c = mgr.Campaign_Get(title);
    if (c is null || c.CampaignId != title || c.MapGroups.Length != 5) return;
    if (!UI::BeginMenu("Turbo | Local practice")) return;
    array<string> tiers = {"01_White","02_Green","03_Blue","04_Red","05_Black"};
    array<string> envs = {"01_Canyon","02_Valley","03_Lagoon","04_Stadium"};
    for (uint i=0; i<5; i++) {
        auto g = c.MapGroups[i];
        if (g is null || g.MapInfos.Length != 40 || !UI::BeginMenu(tiers[i].SubStr(3))) continue;
        for (uint j=0; j<4; j++) {
            if (!UI::BeginMenu(envs[j].SubStr(3))) continue;
            for (uint k=0; k<10; k++) {
                uint n = i*40+j*10+k+1;
                string num = "" + n;
                if (n<10) num = "00"+num;
                else if (n<100) num = "0"+num;
                string file = "Campaigns/"+tiers[i]+"/"+envs[j]+"/"+num+".Map.Gbx";
                for (uint x=0; x<g.MapInfos.Length; x++) {
                    auto m = g.MapInfos[x];
                    if (m is null || !m.IsPlayable || m.MapUid == "" ||
                        string(m.FileName).Replace("\\","/") != file) continue;
                    if (UI::MenuItem(num)) {
                        pending = file;
                        pendingUid = m.MapUid;
                        pendingGroup = i;
                    }
                    break;
                }
            }
            UI::EndMenu();
        }
        UI::EndMenu();
    }
    UI::EndMenu();
}
void Update(float dt) {
    if(!deloadedActive || shading)return;
    auto app = cast<CGameManiaPlanet>(GetApp());
    try { ObserveCopies(app); } catch { CancelWarm();print(getExceptionInfo()); }
    try { TickRoads(app); } catch { RestoreRoads(); }
    try { TickMagnets(app); } catch { CancelWarm(); RestoreMagnets(); }
    try { GateTick(app); } catch { ResetGates(); }
    try { TourWatch(app); } catch { tourArmed=false; }
    try { BoardTick(app); SoloTick(app); CheckReport(app); }
    catch {
        print("Campaign display unavailable. "+getExceptionInfo());
        boardFailed=true;
        ClearBoard();
    }
    if (pending == "") return;
    if (ShowCardBeforeLaunch() || AwaitLight()) return;
    string file = pending;
    string uid = pendingUid;
    pending = pendingUid = "";
    bool grid=boardPlay;boardPlay=false;
    if (job != 0 || restartNeeded || !Ready(app)) return;
    if (grid) {
        if(app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame!="FrameMenuCustom" ||
           !HasBoard() || !board.IsVisible || file!=OfficialFile(selected))return;
    } else if(app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame!="FrameSolo")return;
    auto mgr = app.MenuManager.MenuCustom_CurrentManiaApp.DataFileMgr;
    if (mgr is null) return;
    auto c = mgr.Campaign_Get(title);
    if (c is null || c.CampaignId != title || pendingGroup >= c.MapGroups.Length) return;
    auto g = c.MapGroups[pendingGroup];
    if (g is null) return;
    for (uint x=0; x<g.MapInfos.Length; x++) {
        auto m = g.MapInfos[x];
        if (m is null || !m.IsPlayable || m.MapUid != uid || string(m.FileName).Replace("\\","/") != file) continue;
        if(file.EndsWith("/016.Map.Gbx") || file.EndsWith("/137.Map.Gbx") || file.EndsWith("/173.Map.Gbx")){
            try { ValleyReport(app); }
            catch { print("Valley catalog check unavailable: "+getExceptionInfo()); }
        }
        print("Local practice request "+file+" uid="+uid);
        if(grid){TrackLaunch(uid);soloMap=uid;soloNo=selected;}
        string mode=lagoonReady && useLagoon ? lagoonMode : "";
        print("Turbo solo mode "+mode);
        if(grid && (mode!="" || RoadCounts(uid)!="")){PlanCopies(uid,file,pendingGroup);if(mode!="" && warmUid==""){BeginGates(uid);BeginMagnets(uid);}}
        if(warmUid=="")BeginRoads(uid);
        try { app.ManiaTitleControlScriptAPI.PlayMap(grid && mode!="" ? ShadeRoute(file,uid) : file,mode,""); }
        catch { RestoreRoads(); RestoreMagnets(); ResetGates(); EndRaceUI(); print("Launch failed "+getExceptionInfo()); }
        return;
    }
}
#endif
#if MP4
// Own one local ManiaLink layer on the otherwise empty title front page.
// Never destroy another layer, request a score or modify campaign metadata.
[Setting name="Show the Turbo campaign gallery"]
bool useBoard = true;
CGameManiaAppTitle@ boardOwner;
CGameUILayer@ board;
uint series=0, selected=1, boardSince=0;
bool boardFailed=false, boardDirty=true, boardPlay=false;
int boardPressed=0, boardAction=0;
array<string> tierNames={"01_White","02_Green","03_Blue","04_Red","05_Black"};
array<string> envNames={"01_Canyon","02_Valley","03_Lagoon","04_Stadium"};
array<string> tierInk={"EDF6FF","68ED97","54BCFF","FF6C63","AF9DFF"};
array<string> envInk={"FF975A","A8DB63","32D9CB","76BFFF"};
string Digits(uint v) {return (v<10?"00":(v<100?"0":""))+v;}
string Two(uint v) {return (v<10?"0":"")+v;}
string ClockText(uint v) {
    if(v==0 || v>=3600000) return "--:--.---";
    return ""+(v/60000)+":"+Two((v/1000)%60)+"."+Digits(v%1000);
}
string OfficialFile(uint n) {
    if(n<1 || n>200) return "";
    return "Campaigns/"+tierNames[(n-1)/40]+"/"+envNames[((n-1)/10)%4]+"/"+Digits(n)+".Map.Gbx";
}
CGameCtnChallengeInfo@ OriginalInfo(CGameCtnCampaign@ c,uint n) {
    if(c is null || c.CampaignId!=title || c.MapGroups.Length!=5 || n<1 || n>200)return null;
    auto g=c.MapGroups[(n-1)/40];
    if(g is null || g.MapInfos.Length!=40)return null;
    string file=OfficialFile(n);
    for(uint x=0;x<40;x++){
        auto m=g.MapInfos[x];
        if(m !is null && m.MapUid!="" && string(m.FileName).Replace("\\","/")==file)return m;
    }
    return null;
}
bool HasBoard() {
    if(boardOwner is null || board is null)return false;
    for(uint i=0;i<boardOwner.UILayers.Length;i++)if(boardOwner.UILayers[i] is board)return true;
    return false;
}
void ClearBoard(){
    auto app=cast<CGameManiaPlanet>(GetApp());
    if(app !is null && app.MenuManager !is null && boardOwner !is null &&
       app.MenuManager.MenuCustom_CurrentManiaApp is boardOwner && HasBoard()){
        board.IsVisible=false;
        boardOwner.UILayerDestroy(board);
    }
    statsDirty=true;showStats=false;celebration=0;
    @board=null;@boardOwner=null;
    boardPressed=boardAction=0;
    boardDirty=true;
}
void OnDestroyed(){RestoreRoads();ReleaseSTM();ShadeRestore();RestoreMagnets();ResetGates();EndRaceUI();ClearBoard();}
// Let Openplanet handle its own menus and windows. F3 alone leaves the campaign usable.
bool OverlayHasMouse(){return UI::IsOverlayShown() && UI::WantCaptureMouse();}
int BoardHit(int x,int y){
    if(cardSince!=0)return 0;
    if(board is null || boardDirty || OverlayHasMouse())return 0;
    auto app=cast<CGameManiaPlanet>(GetApp());
    if(!Ready(app) || app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame!="FrameMenuCustom" ||
       app.MenuManager.MenuCustom_CurrentManiaApp !is boardOwner || !HasBoard() || !board.IsVisible || board.LocalPage is null)return 0;
    int w=Display::GetWidth(),h=Display::GetHeight();
    if(w<=0 || h<=0)return 0;
    float scale=Math::Min(float(w)/320.0f,float(h)/180.0f);
    return GalleryHit((x-w*.5f)/scale*5+800,(y-h*.5f)/scale*5+450);
}
UI::InputBlocking OnMouseButton(bool down,int button,int x,int y){
    if(button!=0)return UI::InputBlocking::DoNothing;
    int hit=BoardHit(x,y);
    if(down)boardPressed=hit;
    else{
        int first=boardPressed;boardPressed=0;
        if(first==0)return UI::InputBlocking::DoNothing;
        if(first==hit)boardAction=hit;
        return UI::InputBlocking::Block;
    }
    return hit==0?UI::InputBlocking::DoNothing:UI::InputBlocking::Block;
}
void BoardTick(CGameManiaPlanet@ app){
    if(app is null || app.MenuManager is null || !InTurbo(app)){
        if(board !is null)ClearBoard();
        boardFailed=false;
        rewardsPage=arcade=arcadeLive=tourPage=tourArmed=false;
        return;
    }
    if(board !is null && app.MenuManager.MenuCustom_CurrentManiaApp !is boardOwner)ClearBoard();
    if(job!=0 || restartNeeded || !Ready(app)){
        if(board !is null && HasBoard() && board.IsVisible){
            statsDirty=true;showStats=false;
            board.IsVisible=false;
            boardDirty=true;
        }
        boardPressed=boardAction=0;return;
    }
    string frame=app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame;
    if(frame!="FrameMenuCustom" || !useBoard || leaving || boardFailed){
        if(board !is null)ClearBoard();
        if(frame=="FrameManiaPlanetMain")boardFailed=false;
        return;
    }
    auto page=app.MenuManager.MenuCustom_CurrentManiaApp;
    if(page.ManiaAppUrl.Replace("\\","/").ToLower()!=menuPath || page.DataFileMgr is null)return;
    if(board is null && (page.UILayers.Length!=0 || blankTicks<2 || requested))return;
    if(board !is null && (!HasBoard() || page.UILayers.Length!=1)){ClearBoard();boardFailed=true;return;}
    if(board !is null && !boardDirty && boardAction==0){
        GalleryTick(page);
        if(!board.IsVisible || board.LocalPage is null || board.LocalPage.GetFirstChild("btn50") is null){
            if(Time::Now-boardSince>3000){ClearBoard();boardFailed=true;}
        }
        return;
    }
    auto c=page.DataFileMgr.Campaign_Get(title);
    if(c is null || c.CampaignId!=title || c.MapGroups.Length!=5)return;
    if(board is null){
        @boardOwner=page;
        @board=page.UILayerCreate();
        if(board is null){boardFailed=true;return;}
        boardDirty=true;
    }
    int a=boardAction;boardAction=0;
    if(a==87){rewardsPage=!rewardsPage;statsDirty=boardDirty=true;}
    if(a>=90 && a<=96)rewardFocus=uint(a-90);
    if(a==97)RewardAction();
    if(a==76 || a==77){
        rewardsPage=false;
        bool survival=a==77;
        if(tourRoute.Length==0 || tourSurvival!=survival || tourFlag!=5)MakeTour(survival,false);
        else {showStats=false;tourPage=true;}
    }
    if(a==78 && stats[6]==200){arcade=true;arcadeLive=false;}
    if(a==81){arcadeLive=arcade=false;showStats=true;}
    if(a==82)StartArcade();
    if(a==83){tourPage=false;tourArmed=false;showStats=false;}
    if(a==84 || a==85)MakeTour(tourSurvival,a==85,tourFlag);
    if(a==86)TourLaunch();
    if(a==70){showStats=!showStats;statsDirty=true;boardDirty=true;}
    if(a==75 && stats[5]==200)trophyTheme=Theme()==0?5:(Theme()==5 && stats[6]==200?6:0);
    if(a==71){celebration=0;showStats=true;}
    if(a==72 && nearestTrack!=0){
        showStats=false;selected=nearestTrack;series=(selected-1)/40;boardDirty=true;
    }
    if((a==73 || a==74) && stats[a-68]==200){celebration=uint(a-68);celebrationAt=Time::Now;}
    if(a>=1 && a<=5){series=uint(a-1);selected=series*40+viewEnv*10+1;boardDirty=true;}
    if(a>=60 && a<64){viewEnv=uint(a-60);selected=series*40+viewEnv*10+1;boardDirty=true;}
    if(a>=10 && a<50){selected=series*40+uint(a-10)+1;boardDirty=true;}
    if(a==52){
        ClearBoard();leaving=true;page.Menu_Quit();
        return;
    }
    if(a==50){
        auto m=OriginalInfo(c,selected);
        if(m !is null && m.IsPlayable){
            if(!RoadFilesReady(m.MapUid)){
                ClearBoard();leaving=true;showSetup=true;
                statusLine="Select Install / Resume at stations to collect the original Stadium freewheel roads from Turbo.";
                page.Menu_Quit();return;
            }
            pending=OfficialFile(selected);pendingGroup=series;pendingUid=m.MapUid;
            boardPlay=true;
        }
    }
    if(boardDirty){
        Snapshot(c);
        board.ManialinkPage='<manialink version="3"><quad id="btn50" pos="-160 90" size="320 180" bgcolor="112F" scriptevents="1"/></manialink>';
        board.IsVisible=true;
        boardSince=Time::Now;
        boardDirty=false;
    }
}
#endif

#if MP4
const string photoRoot="Titles/TMTurbo@nadeolabs/Maps/";
CSystemFidFile@ ResolvePhoto(CGameCtnChallengeInfo@ m,const string &in name) {
    auto f=m.Fid;
    if(f !is null && Fids::GetFullPath(f).Replace("\\","/")==photoRoot+name)return f;
    auto folder=Fids::GetFakeFolder("Titles");
    if(folder is null)return null;
    auto parts=(title+"/Maps/"+name).Split("/");
    for(uint j=0;j<parts.Length-1;++j) {
        CSystemFidsFolder@ next=null;
        for(uint k=0;k<folder.Trees.Length;++k) {
            auto sub=cast<CSystemFidsFolder>(folder.Trees[k]);
            if(sub !is null && string(sub.DirName)==parts[j]){@next=sub;break;}
        }
        if(next is null)return null;
        @folder=next;
    }
    for(uint i=0;i<folder.Leaves.Length;++i) {
        auto leaf=folder.Leaves[i];
        if(leaf !is null && string(leaf.FileName)==parts[parts.Length-1]
            && Fids::GetFullPath(leaf).Replace("\\","/")==photoRoot+name)return leaf;
    }
    return null;
}
array<uint> photoStart,photoSize;
array<string> photoSha;
array<UI::Texture@> pictures(201);
array<bool> tried(201);
array<uint> previewAge(201);
uint previewClock=0, previewCount=0;
void ReservePreview(){
    if(previewCount<60)return;
    uint oldest=0;
    for(uint i=1;i<=200;i++){
        if(pictures[i] is null || ((i-1)/10)%4==viewEnv)continue;
        if(oldest==0 || previewAge[i]<previewAge[oldest])oldest=i;
    }
    if(oldest!=0){
        @pictures[oldest]=null;tried[oldest]=false;previewCount--;
    }
}
UI::Font@ condensed;
UI::Font@ bold;
UI::Font@ small;
int hoverX=-1,hoverY=-1;
uint viewEnv=0;
uint artTick=0;
array<uint> medals(40);
array<bool> playable(40);
uint done=0;
array<string> stmDrivers={"by riolu","by riolu","by Laurens","by Laurens","by riolu","by Laurens","by Laurens","by Laurens","by Laurens","by Laurens","by riolu","by NeYo-8826","by Marius89","by NeYo-8826","by riolu","by riolu","by riolu","by NeYo-8826","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by Pac","by riolu","by riolu","by riolu","by riolu","by riolu","by racehans","by racehans","by riolu","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by Pac","by riolu","by riolu","by RedExtra","by RedExtra","by RedExtra","by riolu","by RedExtra","by riolu","by riolu","by riolu","by Marius89","by riolu","by riolu","by Marius89","by riolu","by NeYo-8826","by NeYo-8826","by NeYo-8826","by riolu","by riolu","by riolu","by riolu","by Pac","by riolu","by riolu","by Pac","by riolu","by riolu","by riolu","by riolu","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by riolu","by Zypher","by Zypher","by Zypher","by riolu","by riolu","by Zypher","by Zypher","by riolu","by Zypher","by riolu","by riolu","by Marius89","by riolu","by riolu","by Marius89","by NeYo-8826","by Marius89","by riolu","by riolu","by riolu","by Pac","by riolu","by riolu","by Pac","by riolu","by riolu","by Pac","by Pac","by riolu","by racehans","by racehans","by racehans","by racehans","by racehans","by Tween","by racehans","by Tween","by racehans","by Tween","by riolu","by riolu","by riolu","by RedExtra","by RedExtra","by RedExtra","by Zypher","by riolu","by Zypher","by Zypher","by riolu","by NeYo-8826","by NeYo-8826","by riolu","by Marius89","by riolu","by NeYo-8826","by Marius89","by riolu","by riolu","by riolu","by Pac","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by racehans","by Tween","by riolu","by riolu","by riolu","by Zypher","by Zypher","by Zypher","by riolu","by riolu","by riolu","by riolu","by Marius89","by riolu","by NeYo-8826","by NeYo-8826","by riolu","by Marius89","by NeYo-8826","by Marius89","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by riolu","by Tween","by racehans","by racehans","by racehans","by racehans","by Tween","by Tween","by Tween","by Tween","by Tween"};
array<uint> replayCredit={10,1,4,2,5,0,1,4,3,5,10,11,14,12,15,10,11,14,13,15,10,11,14,12,15,10,11,14,13,15,10,11,14,12,15,10,11,14,13,15,10,11,14,12,5,10,11,14,13,5,10,11,14,12,15,10,11,14,13,15,10,11,14,12,15,10,11,14,13,15,10,11,14,12,15,10,11,14,13,15,10,11,14,12,15,10,11,14,13,15,10,11,14,12,15,10,11,14,13,15,10,11,14,12,15,10,11,14,13,15,10,11,14,12,15,10,11,14,13,15,0,1,4,2,5,0,1,1,3,5,0,1,4,2,5,0,1,4,3,5,0,1,4,2,5,0,1,4,3,5,0,1,4,2,5,0,1,6,3,5,0,1,4,2,5,0,1,4,3,5,0,1,4,2,5,0,1,4,3,5,0,1,4,2,5,0,1,4,3,5,0,1,4,2,5,0,1,4,3,5};
array<string> devStyle={"DISCOVERY","SPEED","TECH","SPEED TECH","SHOW OFF","MULTILAP",""};
string gold,best,author,raceType,rtmDriver;
bool canPlay=false;
void LoadPhotosIndex(){
    photoStart.InsertLast(1981);photoSize.InsertLast(42518);photoSha.InsertLast("7782afa4dabd8ef06efc2ae40250940c26bb55234974b88492328be905d814d7");
    photoStart.InsertLast(1970);photoSize.InsertLast(38181);photoSha.InsertLast("0a4d3e4a5126328661a7084484ccda29d227ff24ac8fc8c25bd82e31b6cf3e3f");
    photoStart.InsertLast(2350);photoSize.InsertLast(23884);photoSha.InsertLast("d54de2f59c206b94ee694677034b08599b532bef6e4e396cb129d59ed4d86404");
    photoStart.InsertLast(1740);photoSize.InsertLast(57757);photoSha.InsertLast("2f76670da6ebb51346d1baa073e6afe5210808179f2349bfa0718ebcbde1c831");
    photoStart.InsertLast(1970);photoSize.InsertLast(50075);photoSha.InsertLast("3d26863c50dc8f5420ccf5755fbcc5a7722b094a0b885065ed43a648371abc05");
    photoStart.InsertLast(2132);photoSize.InsertLast(34189);photoSha.InsertLast("7ec3b638b12071688666edbc120c42a6198954872a6257a95794fc5e842eddf3");
    photoStart.InsertLast(2159);photoSize.InsertLast(25806);photoSha.InsertLast("986ee6797ff6ddb40bcc0b1805f0337dce95cc5327412bd2ddaf44e943b0f354");
    photoStart.InsertLast(2071);photoSize.InsertLast(42738);photoSha.InsertLast("4512881a5e097f3da73c13775c6864d0eeea5afd4bbbc3da6d910ec33bc4f19e");
    photoStart.InsertLast(1689);photoSize.InsertLast(37633);photoSha.InsertLast("74afae6d221484aa2ebff92fcfb3e5c69ad6b21fb09a9c5bcc4a1c7f06ee5d48");
    photoStart.InsertLast(1911);photoSize.InsertLast(48261);photoSha.InsertLast("baf10bc855cae908e540d5fb65c099d9436c94f9e066c6453a3d5aae017ac448");
    photoStart.InsertLast(2228);photoSize.InsertLast(38784);photoSha.InsertLast("0bca289f039a87380e2be850c4b90954aec627271535f882cddc1300b369e59e");
    photoStart.InsertLast(2078);photoSize.InsertLast(28893);photoSha.InsertLast("6f18bb4554e36db602f235873a6ad9c4d7143bad7131d3700d174df905c8cd35");
    photoStart.InsertLast(1828);photoSize.InsertLast(60730);photoSha.InsertLast("1dfc5a5225c809010cd698e729d05151481ca7ef2642fcacb94a4052c6290e8e");
    photoStart.InsertLast(1443);photoSize.InsertLast(57119);photoSha.InsertLast("68e80daae1651e66ad2ddf4b8094f3a2c8f69dc3984d44a8df9e64b69205767b");
    photoStart.InsertLast(1934);photoSize.InsertLast(41689);photoSha.InsertLast("6d173e6943921896a99293bf19297461d62e48515414a669edca40b3204f6529");
    photoStart.InsertLast(1848);photoSize.InsertLast(42128);photoSha.InsertLast("39831350ead34e9a85f8fd91ab78636dd8912bf5052ed32357b9f3356a422839");
    photoStart.InsertLast(2094);photoSize.InsertLast(36276);photoSha.InsertLast("3fdcc7b6c222a717502b3be4451c36be3f89acd4375673268f41aca5230ca225");
    photoStart.InsertLast(1942);photoSize.InsertLast(37091);photoSha.InsertLast("d1524b47eff13800e8971aaf365cdca7309ecf0d6858d105144c5f12fb615919");
    photoStart.InsertLast(1956);photoSize.InsertLast(39028);photoSha.InsertLast("dbdebf2a2ce9629dba4b8922c746315c5c9c6d4cd1dcb2a55274e177466578a2");
    photoStart.InsertLast(1494);photoSize.InsertLast(63174);photoSha.InsertLast("9d7eeea4a34e4799a9272e041964abb990b2eb904267b34bee34cdd56ea559a9");
    photoStart.InsertLast(1921);photoSize.InsertLast(48429);photoSha.InsertLast("3cc459853697f6fa793f2c724aa000525c8e02493eea7dc41352d9a576e59628");
    photoStart.InsertLast(1801);photoSize.InsertLast(47719);photoSha.InsertLast("ffa72faedeec9c99845869af9b4722370147ddc2c080b973f5f69b8cf69d8774");
    photoStart.InsertLast(1687);photoSize.InsertLast(57235);photoSha.InsertLast("9c2bbeab462f6235c250586fa4fd9384f07df334bdf1f2d1390d21e03f9e7502");
    photoStart.InsertLast(1658);photoSize.InsertLast(60629);photoSha.InsertLast("ab522f950c5e6c49954258d43445a7ce69889abfd9f7bb3c65cdf1ee6fffb6db");
    photoStart.InsertLast(1682);photoSize.InsertLast(46252);photoSha.InsertLast("2cbff899446cdfb0dbfe0a35543724a31df74d79d3db496b91c21d7280140da3");
    photoStart.InsertLast(1882);photoSize.InsertLast(42751);photoSha.InsertLast("55813a8eb14daaee3570649efafcd74dc9624b892d3b423fd4370ba9fe96d69e");
    photoStart.InsertLast(2154);photoSize.InsertLast(56901);photoSha.InsertLast("f91b42e9fd31e1c33993c783053cd0775169c29c9cbcc453b6228aa7ff59ed25");
    photoStart.InsertLast(2175);photoSize.InsertLast(38768);photoSha.InsertLast("cfb52146a6bf33f18ddcfb042451fe30500bdd05c90fce17921bd6b7796d5d6f");
    photoStart.InsertLast(2109);photoSize.InsertLast(34999);photoSha.InsertLast("6d4462f34c13f4758850527c9f67cece8f2aba0d22dd93151fd8603d66d0e9ac");
    photoStart.InsertLast(1990);photoSize.InsertLast(50087);photoSha.InsertLast("4d810885e2f529f48200f6de8c12ca63686c6797cfaa90279e86edbeae364719");
    photoStart.InsertLast(3177);photoSize.InsertLast(41565);photoSha.InsertLast("ed1dd4ff2394e0310c3e984f25451942081d6b99c223997a81b70d76b3ec6c77");
    photoStart.InsertLast(2351);photoSize.InsertLast(42241);photoSha.InsertLast("2197eb1d483e878be1bf3f78296a714c53944f74ec368e5de6a0ecad8207f8e9");
    photoStart.InsertLast(2214);photoSize.InsertLast(42696);photoSha.InsertLast("83605c027406c486b45d91a536f69d40512be02375e9edb3d7173182566dc2e8");
    photoStart.InsertLast(2589);photoSize.InsertLast(40952);photoSha.InsertLast("0127410789240f4143561dd710d3362c445e63cf13c5da8c9b260dc5df92711c");
    photoStart.InsertLast(1966);photoSize.InsertLast(41676);photoSha.InsertLast("9cd367e3a9895eb5b9ad2db43e6f8555b83201841b696be9c882c2b3b65e2094");
    photoStart.InsertLast(2749);photoSize.InsertLast(50530);photoSha.InsertLast("6277b88c2ad7c860f59ab3d3d3b35827d2816bc030ece99b928d85748971b299");
    photoStart.InsertLast(3006);photoSize.InsertLast(51144);photoSha.InsertLast("2ddc9232a5af930a1bccff6709c9b5c64ce0b676cd8069dc4f4d95bc2df024cd");
    photoStart.InsertLast(1890);photoSize.InsertLast(27116);photoSha.InsertLast("ea1bfb56958c4a65d82276848aaa62ea18885c15b7f2f65e2411640b8c740579");
    photoStart.InsertLast(2086);photoSize.InsertLast(32364);photoSha.InsertLast("e8600d18f15a87edbbae9b136e9c1f55cacd59c366baf33cfb2bf6642674f1ba");
    photoStart.InsertLast(3409);photoSize.InsertLast(52819);photoSha.InsertLast("bf754d0dcab4419854aa5e84ed34de6527940623c0d5be29388a58b140fe1fec");
    photoStart.InsertLast(1746);photoSize.InsertLast(34717);photoSha.InsertLast("8763a531d7ee6b06f2b2bad83f2880d4499268bf0c21bfd4588b40d6e0d6f15c");
    photoStart.InsertLast(2599);photoSize.InsertLast(34998);photoSha.InsertLast("aeea8d693a5b418a3ba989e8564317ae4f27811278ea8f85dd3672db049a09b8");
    photoStart.InsertLast(2017);photoSize.InsertLast(32677);photoSha.InsertLast("b5bd791848f41dd1f162201582fda4b79dcb1d604540e004a17babf1ed227dbf");
    photoStart.InsertLast(1793);photoSize.InsertLast(41984);photoSha.InsertLast("b298884767fe0010c10fb8011d6ce9c38f7efc2811e7e66b7495bda21886d747");
    photoStart.InsertLast(2128);photoSize.InsertLast(55702);photoSha.InsertLast("1f66f2a6d533db7ffa29504be470bb75909e83aaa498e4b88219466bc20945a8");
    photoStart.InsertLast(1708);photoSize.InsertLast(28039);photoSha.InsertLast("8edae4448d59e73f3466e3f8f34d18613c2ee9f98a27da97559ea7af34177840");
    photoStart.InsertLast(1867);photoSize.InsertLast(38420);photoSha.InsertLast("89a1446896179eca230e3df292229d45fa785c930de561ad052e2c12950d5142");
    photoStart.InsertLast(2396);photoSize.InsertLast(41059);photoSha.InsertLast("7eab6260b854e2b11109c6e9e894ec9a0be24a65924af00fbf3d05510e1642bc");
    photoStart.InsertLast(2096);photoSize.InsertLast(38898);photoSha.InsertLast("ed5bd34cae07eda112bfab3dc45b6a4105c8d8c35e07766e1b47d6098902986b");
    photoStart.InsertLast(2228);photoSize.InsertLast(38683);photoSha.InsertLast("b8b7f33ff1cf83da1335798d560dd99abd3c4467a38a0428d1dca6db987126c0");
    photoStart.InsertLast(1939);photoSize.InsertLast(46988);photoSha.InsertLast("ea23b7b07e79118746b4d88892bb9d2a3078fa7c983ec7018d0d05771914ce86");
    photoStart.InsertLast(1716);photoSize.InsertLast(53691);photoSha.InsertLast("6f68cce6ea856be96f935011a6e5e49a4b6c273ad756b4708da227d775948c4d");
    photoStart.InsertLast(2116);photoSize.InsertLast(25238);photoSha.InsertLast("3da5caf643254752425d9986560f87be38044317dde6e8c844ac937b6ec5c105");
    photoStart.InsertLast(1736);photoSize.InsertLast(36104);photoSha.InsertLast("b7ee6e9c9003f2bfb9b1ab2866ae3ea9a05a211d23556d211aeea6100d5786bf");
    photoStart.InsertLast(2187);photoSize.InsertLast(47156);photoSha.InsertLast("0e89adef11f5530a88fcc2ae4068d033a87a0f93c004ad79861040a4ea4e955a");
    photoStart.InsertLast(1753);photoSize.InsertLast(50964);photoSha.InsertLast("7141946de924fc09de97b54924e10cc9d98789881854bccee50d9f3661afc4a8");
    photoStart.InsertLast(1869);photoSize.InsertLast(36771);photoSha.InsertLast("0b1dd14152f03442538b12a9d7846058362352fc5a4dbdae49f8bd1280358ae4");
    photoStart.InsertLast(1749);photoSize.InsertLast(30526);photoSha.InsertLast("9e11a1551f77b41a1dbaf4eb380519ee0d3d13f6f86967fabc11d015c624c0f8");
    photoStart.InsertLast(2250);photoSize.InsertLast(36252);photoSha.InsertLast("087e5ce6306c6055f965aa5e90a4c59b9a9ebdbfa7aba5f29cec7394df02c1c4");
    photoStart.InsertLast(1968);photoSize.InsertLast(44365);photoSha.InsertLast("57c3f0a9493e478d35c6a4f06cff0d8c332ff5f0562fa92fac9ff537c3b92325");
    photoStart.InsertLast(1810);photoSize.InsertLast(38462);photoSha.InsertLast("1c1f73656db9a00cad1c912699d09850d6b04bec00a62c50cc2f2044200d75e5");
    photoStart.InsertLast(2301);photoSize.InsertLast(24098);photoSha.InsertLast("2cc809a8428edaf8e5aef44a2e899c584d8ddcfaf56f8dbfc0881a442b12b852");
    photoStart.InsertLast(2354);photoSize.InsertLast(45977);photoSha.InsertLast("eda3472672d4d6a40ea30c5762a5352240f248f7ca2bff597eccb792d5d11f2b");
    photoStart.InsertLast(2116);photoSize.InsertLast(45392);photoSha.InsertLast("22c897069e7c16847e11018a58e99ec8c303e148223377eaf4f09b07c88e0cbb");
    photoStart.InsertLast(1741);photoSize.InsertLast(25777);photoSha.InsertLast("e7dbc23ca76ab005bfd0656b200345bfe617359c53f005ad9a4fde2e6555d3b4");
    photoStart.InsertLast(1763);photoSize.InsertLast(45191);photoSha.InsertLast("df2fe23d1b0b94d126cf62c24f99f072c4ec22e4d2bd0ec8bb6dfdb923430ed7");
    photoStart.InsertLast(2092);photoSize.InsertLast(36528);photoSha.InsertLast("6b2a3bf6c06bf2ef16e52c91954bd0d8e926faedd370659b5d3fbab1bcac3a1a");
    photoStart.InsertLast(1787);photoSize.InsertLast(27107);photoSha.InsertLast("c01ec203b0f414986021bcd094d1913bd9616e0bd834cc5fecf3da25238849ed");
    photoStart.InsertLast(1639);photoSize.InsertLast(61683);photoSha.InsertLast("060aed423401c2ebd9847503a51d98e733c7057053ae856c77aff0eed4aa80e2");
    photoStart.InsertLast(2124);photoSize.InsertLast(58175);photoSha.InsertLast("1b13991b54fc1571720908e611f69d6cab1c8876c10323acc89b82b2f1d7bb2c");
    photoStart.InsertLast(2446);photoSize.InsertLast(44683);photoSha.InsertLast("1ec270af5dfe8191184b2ff1d200dfc9e4b22e1322daf6a149e10d13b8defa0e");
    photoStart.InsertLast(3121);photoSize.InsertLast(56091);photoSha.InsertLast("797b933c9ae9274420f7f6a16f7572e7472d1f2242175bd059351155bffa2ad9");
    photoStart.InsertLast(3141);photoSize.InsertLast(51316);photoSha.InsertLast("d852f8936a60b4fa7154941bd1307fefdee4f8b1d63c2e91a5c8f3fe680d40b2");
    photoStart.InsertLast(3593);photoSize.InsertLast(52629);photoSha.InsertLast("a5f151ac5e8787dbdc2f648740fac13d935cf0324d5800ad024ff6bac74608a6");
    photoStart.InsertLast(2261);photoSize.InsertLast(50243);photoSha.InsertLast("f29a71ff66ac42574de92e7d7dc0092004d61bb192ae9fcfee3cc918ccb700ac");
    photoStart.InsertLast(2400);photoSize.InsertLast(58321);photoSha.InsertLast("55dc4fb3c4afd366abe55956ee26218fc171f814c0c6f7117ed3196451cd3676");
    photoStart.InsertLast(3039);photoSize.InsertLast(48002);photoSha.InsertLast("237061a79a5722d99a973ca0fc9a81c383c63620cd876a0fe4023f48a17d4229");
    photoStart.InsertLast(2486);photoSize.InsertLast(55561);photoSha.InsertLast("c714f6193b765e5e4041b6266870d826b7905654bdb5787ea1bae630bfa2695b");
    photoStart.InsertLast(2586);photoSize.InsertLast(49107);photoSha.InsertLast("13da6b26f258538422ae0d9e7d65de14c7e20df882027e104b3d59070d753fc3");
    photoStart.InsertLast(2794);photoSize.InsertLast(51251);photoSha.InsertLast("d596f6a8ca2a66a75ebeb4545b7778078179e147c5382db450f9fcd155c69ffd");
    photoStart.InsertLast(2241);photoSize.InsertLast(47570);photoSha.InsertLast("d6ddd0e0821fda0c07ad32de3c27f0b50608c0bc143f1eee477adb8c9e72f516");
    photoStart.InsertLast(2402);photoSize.InsertLast(27427);photoSha.InsertLast("d52c3bbad3dfc279245f7ca28496ca08e36edd662c54849783e5cc496cefb19b");
    photoStart.InsertLast(2679);photoSize.InsertLast(42924);photoSha.InsertLast("3af943d06dfc6a55f9f8ce3ef0608d8179e9fd5c2f46a8b07907bef098332363");
    photoStart.InsertLast(2048);photoSize.InsertLast(29361);photoSha.InsertLast("132a2ebb313048aa072530921a6300787425bc5b6c23faf44e8f3662168d5c04");
    photoStart.InsertLast(2455);photoSize.InsertLast(44861);photoSha.InsertLast("b614718500db9dceeda12d6cf1fc992d71f04012953e95b12c9381fae66e1720");
    photoStart.InsertLast(2165);photoSize.InsertLast(33703);photoSha.InsertLast("e12807bf9a6be5d8b23700a74c3792d92beb37371ebd0ab0c6b7b116a905ca4b");
    photoStart.InsertLast(2514);photoSize.InsertLast(51354);photoSha.InsertLast("f22c1e94546b8d06cd2788ea7c3d084358c8c3b9f3fa7b7391a7b4a1f159f6e2");
    photoStart.InsertLast(2340);photoSize.InsertLast(33278);photoSha.InsertLast("101c78cc2e60ce21b1cc077bfdfc6d1485b9d6e31a557d2cc85e10913ae358c3");
    photoStart.InsertLast(2086);photoSize.InsertLast(35806);photoSha.InsertLast("1d20a4aa393c186483a09355fdd93e9d9c345ced18f918e3d81dfb802f1bf05d");
    photoStart.InsertLast(2357);photoSize.InsertLast(39720);photoSha.InsertLast("8a25290966dd411dadf937ad30957ea0caf7badf8b5efc04300f9499463e6ed1");
    photoStart.InsertLast(1925);photoSize.InsertLast(43284);photoSha.InsertLast("b77374609bc3835296667ae961722ea80bd0afa9c8d4882e7aae258459398575");
    photoStart.InsertLast(1830);photoSize.InsertLast(47116);photoSha.InsertLast("1addd40d9a9c92ea5644424eda48ad6b246f6b0f08873e2f623b91a81249322c");
    photoStart.InsertLast(2549);photoSize.InsertLast(25697);photoSha.InsertLast("f101a9bf64cf51fc811c3b95db08a59376a3f7adf2d1e9d3e63067becc9e81d0");
    photoStart.InsertLast(1825);photoSize.InsertLast(31378);photoSha.InsertLast("050b50a8e6699b8be97ad716fe0ff02423e2b6cfce697226f0085d4986e5a13e");
    photoStart.InsertLast(1880);photoSize.InsertLast(59270);photoSha.InsertLast("69ce20d5cb0c39ac6c12d6a6aa184b8b816a295831d70009d0fadd16288991b1");
    photoStart.InsertLast(2046);photoSize.InsertLast(37259);photoSha.InsertLast("7efcc5e9556996dd6ce5c11e447a0d047bf4012f86667bff18e48526407add5b");
    photoStart.InsertLast(1974);photoSize.InsertLast(37660);photoSha.InsertLast("d7fc202618c2d21eed610c8a0832ce138c2d40099c6a4b8670d9a4a4df1b1226");
    photoStart.InsertLast(1994);photoSize.InsertLast(43635);photoSha.InsertLast("5f8d801ad8a892c81f9fdb739dfb4d126f9293218e0f6ebe93cf6a2023c44abf");
    photoStart.InsertLast(1968);photoSize.InsertLast(49150);photoSha.InsertLast("8b34bfecd89e6b3f03985f679042f9b6cc9a889758e876512d8be829b73ce2dd");
    photoStart.InsertLast(2133);photoSize.InsertLast(32879);photoSha.InsertLast("451434ca01f8a98a2fc2a096685efcccdbbac8b6e2766ca6ce869c665f3e4e45");
    photoStart.InsertLast(2041);photoSize.InsertLast(35227);photoSha.InsertLast("c20dceabe4b398bd672e260c2d90efe93d40d06fc6f541ec7929db35256b439b");
    photoStart.InsertLast(1853);photoSize.InsertLast(63766);photoSha.InsertLast("627cfdd9c5281737eff89da360b403f5226b3bd49156367cc9f475441ad9b45a");
    photoStart.InsertLast(2024);photoSize.InsertLast(38204);photoSha.InsertLast("5fe7b4988683c48478484a0ae1c0a1091c8b5a06c45aa98363d0a28934571f82");
    photoStart.InsertLast(1774);photoSize.InsertLast(43084);photoSha.InsertLast("7a946b33223ed036b7a2be9a923db84d13ff9a88acc41db568addd267c11138e");
    photoStart.InsertLast(1848);photoSize.InsertLast(47154);photoSha.InsertLast("39e24baddeceda6a417e7a71ecf083777bb271e54ac2ed18839a6baf01a6ccd1");
    photoStart.InsertLast(1931);photoSize.InsertLast(36570);photoSha.InsertLast("d4c930025667e5e6b0fbe36848e554abbdb412140bdf41ca7035983c16b10c94");
    photoStart.InsertLast(1873);photoSize.InsertLast(28775);photoSha.InsertLast("af462933eb0fdec1ca8d73b3103036b984e1d557cd75ce4832279214bf2189fd");
    photoStart.InsertLast(2321);photoSize.InsertLast(68554);photoSha.InsertLast("4af3f0ad82e19ba753061f402e66da2702f0f175c1bc958a6fc3460fce514376");
    photoStart.InsertLast(1811);photoSize.InsertLast(35588);photoSha.InsertLast("b1f7fcb4c12de8b5bffbed717a55253a725c2cb25912b505a8fbe1c148ea89d1");
    photoStart.InsertLast(2126);photoSize.InsertLast(54253);photoSha.InsertLast("a692c0144e893dae469687ed5b4f47df524bb3b879adffa70a9c84c595dc644f");
    photoStart.InsertLast(2456);photoSize.InsertLast(46506);photoSha.InsertLast("d5dd37350cbde2880139a95111d495cf4591064dca89eeef8bd2a1f8a5efe369");
    photoStart.InsertLast(2805);photoSize.InsertLast(59956);photoSha.InsertLast("9603874bcf99a71c91a918216205abab1049de71235e9fbcaff61608a3ddc7ba");
    photoStart.InsertLast(2850);photoSize.InsertLast(42649);photoSha.InsertLast("038191446893e46b43e651df6944167e9f233c628f1081a5697f0725b5db48e4");
    photoStart.InsertLast(2489);photoSize.InsertLast(56068);photoSha.InsertLast("30ed4007188419fa97013b98067469c7b868cea2c5bf1ce1fad6ee085a120d07");
    photoStart.InsertLast(2075);photoSize.InsertLast(50776);photoSha.InsertLast("6ace08450d9268b048a8fd2e43d512df0c2add65b22e415a94cdeda2fc7732a5");
    photoStart.InsertLast(2758);photoSize.InsertLast(46639);photoSha.InsertLast("63ac172867be90814643b8f611ae3652900bfde311aa4931fa2875a7656e1d90");
    photoStart.InsertLast(3323);photoSize.InsertLast(57291);photoSha.InsertLast("097af9702770105cf51d27e24cf69e5fa2c43a84317028690bbbb649c47bf8ac");
    photoStart.InsertLast(3522);photoSize.InsertLast(47837);photoSha.InsertLast("b669f509a87affe3aa749a656d631afdf7a23022907cab370f0501bd77dd4b45");
    photoStart.InsertLast(2409);photoSize.InsertLast(48004);photoSha.InsertLast("8af045cce5846f574e5f3f08e6bb5ddb5ae982905b2473f9b7b7c200fac76b0e");
    photoStart.InsertLast(2846);photoSize.InsertLast(53992);photoSha.InsertLast("f17adfbdd619c2d8f9253b60acae4d413f5395fb42f6a1e260b94b1d69165ff1");
    photoStart.InsertLast(2040);photoSize.InsertLast(36209);photoSha.InsertLast("2ff6dcba331155fa5fc23cd0363dc6d5d7a43759d52c8e74c209b65754432f9d");
    photoStart.InsertLast(2363);photoSize.InsertLast(56224);photoSha.InsertLast("be654488f8f1936f4cabe251e1a289606b215ea945f15e1158a051d3ca7f3cc1");
    photoStart.InsertLast(2906);photoSize.InsertLast(35634);photoSha.InsertLast("2cb2a95e7a656b973a910b9f46eb188c31e8f31adacc3dae3f54249c778fe2bf");
    photoStart.InsertLast(2061);photoSize.InsertLast(51525);photoSha.InsertLast("1c302c14daf3bd2db17b0b07be26b2f5efdbe7979f2659674fbd1e1d0fcc9302");
    photoStart.InsertLast(2348);photoSize.InsertLast(56181);photoSha.InsertLast("b404c679fb7be994855b9cb23d35c268406e061f1601318bbad00137ea55037e");
    photoStart.InsertLast(2196);photoSize.InsertLast(31857);photoSha.InsertLast("942bee14a1f0dba17e3b057131366952273e19fbf205b3d6b097405cc2842f74");
    photoStart.InsertLast(1936);photoSize.InsertLast(46983);photoSha.InsertLast("2aa480eb570d8e635dacbf6e7fc130eb07a44101f2c421e71c59c6e5abad2975");
    photoStart.InsertLast(2290);photoSize.InsertLast(41401);photoSha.InsertLast("6ea3b1c7174038e25043761367d2b681cac15be7b202c86ac13cbc532ea54357");
    photoStart.InsertLast(2234);photoSize.InsertLast(44146);photoSha.InsertLast("26c537fe8f0fca50d77f9979fa4f5f7c377aca8cf62f89704e4aca0163a49eae");
    photoStart.InsertLast(1937);photoSize.InsertLast(45229);photoSha.InsertLast("969e361affca39bfea4c5624a660943e979ede3bbe53ae577edac18508e9a8b0");
    photoStart.InsertLast(2240);photoSize.InsertLast(65298);photoSha.InsertLast("1cc5bff5e169ac8c40b913e833630bea2b101cff9bb4fbd59d73e9a8b5e01ce3");
    photoStart.InsertLast(1813);photoSize.InsertLast(62810);photoSha.InsertLast("6c7516f6aab9ef9598f2ab8a92aab3c7669d82f0f42d3f3fe039edc5ff3731f7");
    photoStart.InsertLast(2478);photoSize.InsertLast(52926);photoSha.InsertLast("8b1b9ecd56fdb5e1609bfd3101026fdfcbcd72e72f914384b641976c387d546d");
    photoStart.InsertLast(2007);photoSize.InsertLast(25642);photoSha.InsertLast("e4faec5cd9a4c608b4daf0e27266d5f68c381f8beb17c17bf16d6a2aeec35a43");
    photoStart.InsertLast(2578);photoSize.InsertLast(28844);photoSha.InsertLast("b4a465c4d017e5c822704f8292c93ac99fad66f76256aff42804ba9019d862da");
    photoStart.InsertLast(2095);photoSize.InsertLast(50097);photoSha.InsertLast("0bbbdff4d1845b19f99ad9c5ee8947c464546074dbac0c071686f529a92ddbfe");
    photoStart.InsertLast(2482);photoSize.InsertLast(38985);photoSha.InsertLast("f0324f925c0342eed46ca351119e97b4cdc60cb6665d489e7b5b4c84b97f3918");
    photoStart.InsertLast(1771);photoSize.InsertLast(59540);photoSha.InsertLast("cebd7ef0f9a48c3965198e5a8a70c790d03b55b6ffe463f066352adc7a426c76");
    photoStart.InsertLast(1824);photoSize.InsertLast(45518);photoSha.InsertLast("9363d7d07110139830fe8f33d68b6576a18da0ee7d0a603c5ffbcba338e79470");
    photoStart.InsertLast(2050);photoSize.InsertLast(32772);photoSha.InsertLast("66e0085f4f410ec2fa7921398e5ab52e848291d7e4621a769020b0f9aacc69c8");
    photoStart.InsertLast(2124);photoSize.InsertLast(59230);photoSha.InsertLast("e1af3e10beae11db9ab548016467a0705c47b1a7ddd22cc43c05ac58c2cbb392");
    photoStart.InsertLast(2320);photoSize.InsertLast(40283);photoSha.InsertLast("83db6d4ac408c087826a0b3736efd24468db545dc949590dd16f2908cf7bd470");
    photoStart.InsertLast(2718);photoSize.InsertLast(54034);photoSha.InsertLast("e5c7912ffa168faa2b1a47abe0ff384af5e6762b31ce44cf6afd771ec5441ad5");
    photoStart.InsertLast(2073);photoSize.InsertLast(31428);photoSha.InsertLast("0f982ca2ad5f9b8df01c5106ede97ad5f557ce3a2681d3886b0bc7430f598411");
    photoStart.InsertLast(2001);photoSize.InsertLast(13440);photoSha.InsertLast("edb2b9f70d5fcc06b9caf974a8db265e79a2c1474dd56bd42e1dfed89520d115");
    photoStart.InsertLast(1958);photoSize.InsertLast(50852);photoSha.InsertLast("726e47799ff8f60a21dbaaa1135e8554ac8408fa3ae5380bad68c96700c6af0a");
    photoStart.InsertLast(2337);photoSize.InsertLast(31444);photoSha.InsertLast("8075cf07939dd0df18ca259be6e7d5b32e7f525797189fca47058da0021d308e");
    photoStart.InsertLast(2333);photoSize.InsertLast(76447);photoSha.InsertLast("ab7932e0336c465f93a1857b77fbac292321e9a0bb3e2ade3a3cf003fd38218a");
    photoStart.InsertLast(2253);photoSize.InsertLast(48514);photoSha.InsertLast("f60a659e75ac0a7620af93c6413eb0ea9c45eab200a0e74a37216df4acc865a0");
    photoStart.InsertLast(1992);photoSize.InsertLast(44474);photoSha.InsertLast("2ca1564af9ebbe309da26ec819d3472807d88986d95cb821bb28cf00c2b54335");
    photoStart.InsertLast(2586);photoSize.InsertLast(36178);photoSha.InsertLast("af5157dfc32f95aa1fd3376e302189d7e88d5717d10287fb170a5bc5f8d0fdcd");
    photoStart.InsertLast(2540);photoSize.InsertLast(29980);photoSha.InsertLast("cba86bd0de3c34d3928449f3d111155a978cff73981f0ef6fda8eb9eff99a449");
    photoStart.InsertLast(2537);photoSize.InsertLast(48907);photoSha.InsertLast("7b16d4f0518cfdbd57d793af616ad4271f7ea695097f2edaf25e39f3fdafeeda");
    photoStart.InsertLast(2482);photoSize.InsertLast(34234);photoSha.InsertLast("b90552e34b142a5f99880bd32a959f2ad344553b10fade732702c16525102451");
    photoStart.InsertLast(2648);photoSize.InsertLast(49840);photoSha.InsertLast("194eb4d56f84c4c68771a2f3895a36046c750eb6d53551329af38f281510a1b9");
    photoStart.InsertLast(3039);photoSize.InsertLast(53782);photoSha.InsertLast("b7c1d84e0f40e6daf3bcc5d8dbdfe6fc61474984af6a74e8eb175756f0780fdb");
    photoStart.InsertLast(2898);photoSize.InsertLast(48758);photoSha.InsertLast("0c5a426900c32ad8a865b9c64259555cef86e238b2f0a92b3862a2966accfa72");
    photoStart.InsertLast(2283);photoSize.InsertLast(45322);photoSha.InsertLast("e43ff21f5f4b202b6f5919a803710e7e3adfc79721e801566297461d1b2515e3");
    photoStart.InsertLast(2785);photoSize.InsertLast(50655);photoSha.InsertLast("c26765efd7dbd5021798775458835b7b1b7daa35c63c8f507707972a3ca4bfd6");
    photoStart.InsertLast(3073);photoSize.InsertLast(45573);photoSha.InsertLast("7ccb85bb05ef8e16d3308b076e2e7a2bab23b74f3b115138ac24c50a8ad017f3");
    photoStart.InsertLast(2477);photoSize.InsertLast(38514);photoSha.InsertLast("d3bf422dd157a59d906ad50c2a35797a60156b8bba9a255ca198f89221b86ba4");
    photoStart.InsertLast(2474);photoSize.InsertLast(35077);photoSha.InsertLast("9154d5d5f6dfa01cf5296d01502f010052dd3a33f280d5d415b04ca2c5cc1f15");
    photoStart.InsertLast(2394);photoSize.InsertLast(37067);photoSha.InsertLast("2e300045b3a57264a7afc73072f8872811d456475cbe877c1fcd74cd726f9701");
    photoStart.InsertLast(2105);photoSize.InsertLast(38792);photoSha.InsertLast("4e705e5859afe112e42ad7e700c6e27d2c2d741c050f0c8b99d7f4809081c37e");
    photoStart.InsertLast(2756);photoSize.InsertLast(23909);photoSha.InsertLast("ab1f7377fff21ab6219612b88ad62e1d54286d6108b625e55d9a2c98ff4a52a1");
    photoStart.InsertLast(1980);photoSize.InsertLast(40968);photoSha.InsertLast("7dd44eabeb4d181983977945d50367ef5daeabb6c1111c26004339e31025ebb6");
    photoStart.InsertLast(2101);photoSize.InsertLast(21894);photoSha.InsertLast("e700e8b40817c3643df698095138573663c0efbd23f308dad08bbbb0c4da229e");
    photoStart.InsertLast(2616);photoSize.InsertLast(53388);photoSha.InsertLast("51719e529b5fafdc3a0af2bc11dbd27cb971d5b92c2f2c44ea7b6d09d7c3bca6");
    photoStart.InsertLast(2419);photoSize.InsertLast(48504);photoSha.InsertLast("d7f7772667ab120cc178991b4d2356bff24b5f79e0647dcdc516593fd1ddea0f");
    photoStart.InsertLast(2861);photoSize.InsertLast(38260);photoSha.InsertLast("4ad52ade638c68315db7caff1859bb8ad37647dbce566a4740a3108f92c72203");
    photoStart.InsertLast(2181);photoSize.InsertLast(57411);photoSha.InsertLast("276c79d998ccee48afbe3ae68d6fdcf238c7a7ae88d286efff17d0ff3204d877");
    photoStart.InsertLast(2011);photoSize.InsertLast(46992);photoSha.InsertLast("2b5b8b2cdfd80275fe8d45f0cfc2ca0b0494dc263d6b7432a14132edee196b0e");
    photoStart.InsertLast(2405);photoSize.InsertLast(29159);photoSha.InsertLast("b06ba0ffa06dc6a5d2e49afbc9934354a6bf2d965454a7fc49e696c4662b409c");
    photoStart.InsertLast(2071);photoSize.InsertLast(39452);photoSha.InsertLast("be3fe9f3f233ebb405b893c714a260b9748c87dbecc33fc278ee72adb4e501c1");
    photoStart.InsertLast(1889);photoSize.InsertLast(39040);photoSha.InsertLast("a7c85b14e161ea1a0d02b74cbea61360831f1c821e2998819f97bb051e2d5b4e");
    photoStart.InsertLast(3152);photoSize.InsertLast(38723);photoSha.InsertLast("46b272726ab102270b4ffbb2b26fe8eaad454f26c344ed1fd9bc058ae1f925c5");
    photoStart.InsertLast(2364);photoSize.InsertLast(47354);photoSha.InsertLast("c10339a90178bff47c51d8165790a447f8b42e4a81576f33b090d941cc1f85d8");
    photoStart.InsertLast(2300);photoSize.InsertLast(37655);photoSha.InsertLast("4849759074f472557dc93a392590a3713beed267993d312b5d7ed49c8a2130ec");
    photoStart.InsertLast(2191);photoSize.InsertLast(47683);photoSha.InsertLast("f2f158764f80632cfb6dcd65707bae775835507732e73a2c0fc6a896db9b56b3");
    photoStart.InsertLast(2644);photoSize.InsertLast(40950);photoSha.InsertLast("224876b2db5e17ff16c241ca2ad4b0b674c72080f2706541fdd175b6747d7f12");
    photoStart.InsertLast(2412);photoSize.InsertLast(50273);photoSha.InsertLast("e3fe0a9653d84656c38b3cc860a561cfebdc0df8cf5d85a3eb43ed8c8de598f1");
    photoStart.InsertLast(2313);photoSize.InsertLast(42722);photoSha.InsertLast("de348aafe046633c32d9e53521d4de37f4f7648a165d4c0e0e143f6145101567");
    photoStart.InsertLast(2487);photoSize.InsertLast(29092);photoSha.InsertLast("c6e4ae2f14920b5ec298f687086eeebef4d4c8e50870c1b9373053be74d7609f");
    photoStart.InsertLast(2482);photoSize.InsertLast(39432);photoSha.InsertLast("f948f721e328242a4354a1bd068a89254e7c6cf6909b302848517fe9068fca20");
    photoStart.InsertLast(2355);photoSize.InsertLast(24748);photoSha.InsertLast("3034f5a2f1fe17aaddbb8074f42ffc3c1ecc9318baf7b4932953f2983c8a2e6d");
    photoStart.InsertLast(2411);photoSize.InsertLast(59945);photoSha.InsertLast("e9b4c6b0f61b37eecb714b72a118043a2d1f3390218131d319ba1fed56d8775f");
    photoStart.InsertLast(2911);photoSize.InsertLast(37760);photoSha.InsertLast("85dac48eadc437383bb10149f768333da3daea2ccacdb6e6694056a08440360f");
    photoStart.InsertLast(1991);photoSize.InsertLast(25547);photoSha.InsertLast("ca464562b43a1ff3ed7e1ac928fd747150b844b2f5c40de36ab86caf9c6c86db");
    photoStart.InsertLast(2482);photoSize.InsertLast(38050);photoSha.InsertLast("ec8989842d393e2365360a7d04f8b1ae1fe7f86e1c9dad50b8ea9c17ae18590d");
    photoStart.InsertLast(2928);photoSize.InsertLast(38259);photoSha.InsertLast("aecdd68d5241ded3c78c1d9d4887dc8fe68129095220d61e13230955bd165aa1");
    photoStart.InsertLast(3180);photoSize.InsertLast(40008);photoSha.InsertLast("589cae333467ca6b00c5258e855b1e490781c3a997e1212df7c62912b5011539");
    photoStart.InsertLast(3530);photoSize.InsertLast(31539);photoSha.InsertLast("bcc8a404421b619d447175bb23598c8b9c71743a28bfa1e5a1ff4629e6dd8361");
    photoStart.InsertLast(2516);photoSize.InsertLast(40694);photoSha.InsertLast("5d218add23779c203473e5ff120e99fb86d3fb51e14a9c6610f6f185ecc091e7");
    photoStart.InsertLast(2574);photoSize.InsertLast(55583);photoSha.InsertLast("1e27c6ac5068f7b37750cb19ea3f1fa6db3e72cb25806bb3dc9b1c8b6e5f61f8");
    photoStart.InsertLast(2327);photoSize.InsertLast(28508);photoSha.InsertLast("152af0e99707d71b4dbdb04cb4a308fcfd944f96273d43767d5c6fc7c26fb118");
    photoStart.InsertLast(2685);photoSize.InsertLast(43957);photoSha.InsertLast("34e673073b097bf6a719d1e25e9db0678f3c4ccc7f5653e3c576fd6ecb3b4b02");
    photoStart.InsertLast(3406);photoSize.InsertLast(59898);photoSha.InsertLast("d66bdb01c06153988a77ea2692e99280ec60af45378422c709272507e6ce506f");
    photoStart.InsertLast(2863);photoSize.InsertLast(44401);photoSha.InsertLast("d1eded87c7b14181de642992c4d9828fa58af4c8897e97159a95a0c5b98a0347");
    photoStart.InsertLast(2528);photoSize.InsertLast(51018);photoSha.InsertLast("5f28dd0dc8ed305e8e4de31c20ab1fab61382b022886e846c6c75db4ae1ecb4d");
    photoStart.InsertLast(3180);photoSize.InsertLast(40729);photoSha.InsertLast("3fd2731d58fe9671421d055467b626b71b986b780a0d4a10b3d05d97c73637b6");
}
void Snapshot(CGameCtnCampaign@ c){
    if(statsDirty)ReadStats(c);
    viewEnv=((selected-1)/10)%4;
    // Preserve decoded previews across flags. Retry only failed tiles on a revisit.
    uint pageStart=series*40+viewEnv*10+1;
    for(uint n=pageStart;n<pageStart+10;n++){
        previewAge[n]=++previewClock;
        if(pictures[n] is null)tried[n]=false;
    }
    needRoadUpdate=false;done=0;canPlay=false;raceType=rtmDriver="";
    gold=best=author="--:--.---";
    for(uint i=0;i<40;i++){
        uint n=series*40+i+1;
        auto m=OriginalInfo(c,n);
        medals[i]=0;playable[i]=false;
        if(m is null)continue;
        playable[i]=m.IsPlayable;
        medals[i]=RankFor(m,n);
        if(medals[i]>0 && medals[i]<=6)done++;
        if(n!=selected)continue;
        canPlay=m.IsPlayable;
        try{needRoadUpdate=canPlay && !RoadFilesReady(m.MapUid);}catch{needRoadUpdate=RoadTrack(n);}
        gold=ClockText(m.TMObjective_GoldTime);
        author=ClockText(m.TMObjective_AuthorTime);
        best=ClockText(m.BestTime);
        uint code=replayCredit[n-1];
        rtmDriver=code>=10?"Hansen":"PapyChampy";
        raceType=devStyle[code%10];
        if(m.TMObjective_IsLapRace)raceType+=(raceType==""?"":"   /   ")+m.TMObjective_NbLaps+" LAPS";
    }
}
void Preview(CGameCtnCampaign@ c,uint n){
    if(tried[n])return;
    tried[n]=true;
    auto m=OriginalInfo(c,n);
    if(m is null || !m.IsPlayable)return;
    string key=OfficialFile(n);
    string root=IO::FromDataFolder("Extract/"+photoRoot);
    string path=FindExisting(root,key);
    if(path==""){
        auto f=ResolvePhoto(m,key);
        if(f is null || f.ByteSize>16777216 || !Fids::Extract(f,false))return;
        path=FindExisting(root,key);
    }
    if(path=="" || IO::FileSize(path)<photoStart[n-1]+photoSize[n-1])return;
    auto data=ReadPart(path,photoStart[n-1],photoSize[n-1]);
    if(Fingerprint(data,photoSize[n-1])!=photoSha[n-1])return;
    ReservePreview();
    @pictures[n]=UI::LoadTexture(data);
    if(pictures[n] !is null){previewCount++;previewAge[n]=++previewClock;}
}
void GalleryTick(CGameManiaAppTitle@ page){
    if(boardDirty || board is null || !board.IsVisible || !HasBoard())return;
    if(arcade)return;
    if(tourPage){
        if(Time::Now-artTick<24)return;
        uint from=tourSurvival?(Math::Min(tourIndex,uint(199))/5)*5:0;
        for(uint i=0;i<5 && from+i<tourRoute.Length;i++){
            uint n=tourRoute[from+i];
            if(tried[n])continue;
            auto c=page.DataFileMgr.Campaign_Get(title);
            if(c !is null && c.CampaignId==title)Preview(c,n);
            artTick=Time::Now;return;
        }
        return;
    }
    uint first=series*40+viewEnv*10+1;
    uint started=Time::Now,loaded=0;
    // Selected tile first, then the other flags for this environment.
    for(uint j=0;j<50;j++){
        if(j==10 && (loaded>0 || Time::Now-artTick<32))return;
        uint n=1+((first-1+40*(j/10)+(selected-first+j)%10)%200);
        if(tried[n])continue;
        auto c=page.DataFileMgr.Campaign_Get(title);
        if(c is null || c.CampaignId!=title)return;
        try{Preview(c,n);}catch{tried[n]=true;print("No local preview "+n+" "+getExceptionInfo());}
        artTick=Time::Now;
        if(j>=10 || ++loaded>=4 || Time::Now-started>=3)return;
    }
}
int GalleryHit(float x,float y){
    if(arcade){
        if(y>=42 && y<=103 && x>=1220 && x<1470)return 81;
        if(!arcadeLive && y>=514 && y<579 && x>=404 && x<1196)return 82;
        return 0;
    }
    if(rewardsPage)return RewardHit(x,y);
    if(tourPage)return TourHit(x,y);
    if(celebration!=0)return x>=670 && x<930 && y>=520 && y<578?71:0;
    if(showStats){
        if(y>=22 && y<116 && x>=150 && x<540)return 70;
        if(y>=779 && y<837 && stats[5]==200){
            if(x>=755 && x<970)return 76;
            if(x>=983 && x<1198 && stats[6]==200)return 77;
            if(x>=1210 && x<1440 && stats[6]==200)return 78;
        }
        if(stats[5]==200 && x>=160 && x<744 && y>=779 && y<837)return 75;
        if(y>=707 && y<767){
            if(nearestTrack!=0 && x>=160 && x<744)return 72;
            if(stats[5]==200 && x>=808 && x<1120)return 73;
            if(stats[6]==200 && x>=1128 && x<1440)return 74;
        }
        return 0;
    }
    if(y>=20 && y<55 && x>=715 && x<837)return 87;
    if(y>=55 && y<117 && x>=715 && x<837)return 70;
    if(y>=26 && y<122 && x>=850 && x<1440)return 1+int(x-850)/118;
    if(y>=135 && y<200 && x>=160 && x<1440)return 60+int(x-160)/320;
    if(y>=219 && y<513 && x>=160 && x<1440 && int(x-160)%256<252 && int(y-219)%149<145)
        return 10+int(viewEnv)*10+5*(int(y-219)/149)+int(x-160)/256;
    if(y>=558 && y<639 && x>=1176 && x<1440)return 50;
    if(y>=30 && y<80 && x>=154 && x<300)return 52;
    return 0;
}
float sc=1,dx=0,dy=0;
vec2 Point(float x,float y){return vec2(dx+x*sc,dy+y*sc);}
vec4 Box(float x,float y,float w,float h){return vec4(dx+x*sc,dy+y*sc,w*sc,h*sc);}
void OnMouseMove(int x,int y){hoverX=x;hoverY=y;}
void DrawGallery(){
    auto d=UI::GetBackgroundDrawList();
    float w=float(Display::GetWidth()),h=float(Display::GetHeight());
    if(w<320 || h<180)return;
    sc=Math::Min(w/1600.0f,h/900.0f);
    dx=(w-sc*1600)*0.5f;dy=(h-sc*900)*0.5f;
    int hot=OverlayHasMouse()?0:GalleryHit((hoverX-dx)/sc,(hoverY-dy)/sc);
    uint first=series*40+viewEnv*10+1;
    vec4 white=vec4(1,1,1,1),yellow=vec4(1,.87f,.08f,1),navy=vec4(.05f,.05f,.06f,1);
    vec4 pale=vec4(.82f,.89f,.94f,1),dim=vec4(.01f,.01f,.015f,.64f);
    array<vec4> flags={white,vec4(.23f,.92f,.44f,1),vec4(.14f,.63f,1,1),vec4(1,.22f,.18f,1),vec4(.06f,.07f,.09f,1)};
    array<vec4> prizes={white,pale,vec4(.9f,.5f,.23f,1),vec4(.82f,.89f,1,1),yellow,vec4(.17f,.95f,.53f,1)};
    d.AddRectFilled(vec4(0,0,w,h),navy);
    if(pictures[selected] !is null)d.AddImage(pictures[selected],vec2(0,h),vec2(w,-h));
    vec4 sky=vec4(.02f,.02f,.025f,.63f),shade=vec4(.01f,.04f,.09f,.3f);
    d.AddRectFilledMultiColor(vec4(0,0,w,h),sky,sky,shade,shade);
    d.AddRectFilledMultiColor(vec4(0,0,w,h),vec4(0,0,0,0),vec4(0,0,0,0),dim,dim);
    if(Theme()!=0){
        d.AddRectFilled(Box(0,0,1600,900),Theme()==5?vec4(0,.14f,.11f,.52f):vec4(.08f,.01f,.16f,.56f));
        d.AddRectFilled(Box(160,64,4,48),TrophyColor(0));
    }
    if(arcade){DrawArcade(hot);return;}
    if(rewardsPage){DrawRewards(hot);return;}
    if(tourPage){DrawTour(hot);return;}
    if(celebration!=0){DrawVictory(hot);return;}
    if(showStats){DrawStats(hot);return;}
    d.AddRectFilled(Box(715,20,122,32),hot==87?white:dim);
    d.AddText(Point(776,36)-UI::MeasureString("REWARDS",bold,16*sc)*0.5f,hot==87?navy:white,"REWARDS",bold,16*sc);
    d.AddRectFilled(Box(715,55,122,62),hot==70?white:dim);
    d.AddText(Point(776,86)-UI::MeasureString("STATS",bold,18*sc)*0.5f,hot==70?navy:white,"STATS",bold,18*sc);
    d.AddText(Point(160,30),hot==52?white:pale,"STATIONS",bold,15*sc);
    if(Theme()==0)d.AddRectFilled(Box(160,64,4,48),white);
    d.AddText(Point(179,51),white,"Trackmania Turbo",small,45*sc);
    d.AddText(Point(545,53),white,"Campaign",small,30*sc);
    d.AddText(Point(545,96),white,Two(done)+" / 40   FINISHED",bold,14*sc);
    for(int i=0;i<5;i++){
        int x=850+118*i;
        bool on=uint(i)==series;
        d.AddRectFilled(Box(x,55,116,57),on?white:(hot==i+1?sky:dim));
        d.AddRectFilled(Box(x,112,116,5),flags[i]);
        array<int> pad={29,26,35,40,29};
        d.AddText(Point(x+pad[i],71),on?navy:white,tierNames[i].SubStr(3).ToUpper(),bold,18*sc);
    }
    for(int e=0;e<4;e++){
        int x=160+320*e;
        bool on=uint(e)==viewEnv;
        d.AddRectFilled(Box(x,141,319,58),on?white:(hot==60+e?sky:dim));
        d.AddText(Point(x+24,151),on?navy:white,envNames[e].SubStr(3).ToUpper(),condensed,28*sc);
        int count=0;
        for(int i=0;i<10;i++)if(medals[10*e+i]>0)count++;
        d.AddText(Point(x+238,163),on?navy:pale,Two(count)+" / 10",bold,15*sc);
    }
    for(uint i=0;i<10;i++){
        uint n=first+i,k=n-1-40*series;
        int x=160+256*int(i%5),y=219+149*int(i/5);
        bool on=n==selected;
        d.AddRectFilled(Box(x,y,252,145),navy);
        if(pictures[n] !is null)d.AddImage(pictures[n],Point(x,y+145),vec2(252,-145)*sc);
        auto clear=vec4(0,0,0,0);
        d.AddRectFilledMultiColor(Box(x,y+66,252,79),clear,clear,dim,dim);
        if(!playable[k])d.AddRectFilled(Box(x,y,252,145),dim);
        d.AddText(Point(x+189,y+91),dim,Digits(n),condensed,39*sc);
        d.AddText(Point(x+188,y+89),white,Digits(n),condensed,39*sc);
        if(medals[k]>0 && medals[k]<7){
            auto metal=medals[k]==6?vec4(.08f,.94f,.86f,1):prizes[medals[k]];
            array<string> labels={"","FINISHED","BRONZE","SILVER","GOLD","RTM","STM"};
            d.AddRectFilled(Box(x,y,102,32),dim);
            d.AddText(Point(x+12,y+7),metal,labels[medals[k]],bold,14*sc);
        }
        if(on || hot==10+int(k))d.AddRect(Box(x+2,y+2,248,141),Theme()==0?white:TrophyColor(float(i)),0,on?4*sc:2*sc);
    }
    TrophyTrim();
    d.AddRectFilled(Box(160,544,1280,109),dim);
    d.AddText(Point(186,557),pale,raceType,small,17*sc);
    d.AddText(Point(186,578),white,"TRACK  "+Digits(selected),condensed,40*sc);
    array<string> headings={"PERSONAL BEST","GOLD","RTM","STM"},values={best,gold,author,ClockText(superTime[selected-1])};
    for(int i=0;i<4;i++){
        int x=445+179*i;
        d.AddText(Point(x,562),i==3?vec4(.08f,.94f,.86f,1):(i==0?pale:prizes[i+3]),headings[i],bold,16*sc);
        d.AddText(Point(x,586),white,values[i],condensed,32*sc);
    }
    d.AddText(Point(803,620),pale,"by "+rtmDriver,bold,15*sc);
    if(stmDrivers[selected-1]!="")d.AddText(Point(982,620),pale,stmDrivers[selected-1],bold,15*sc);
    d.AddRectFilled(Box(1176,558,264,81),canPlay?(hot==50?pale:white):pale);
    string playLabel=needRoadUpdate?"UPDATE ROADS":canPlay?"PLAY   "+Digits(selected):"UNAVAILABLE";
    d.AddText(Point(1308,598.5f)-UI::MeasureString(playLabel,condensed,35*sc)*0.5f,navy,playLabel,condensed,35*sc);
}
void Render(){
    try{DrawRaceUI(cast<CGameManiaPlanet>(GetApp()));}
    catch{EndRaceUI();print("Race display stopped. "+getExceptionInfo());}
    if(cardSince>0)return;
    if(board is null || boardDirty || !HasBoard() || !board.IsVisible || board.LocalPage is null)return;
    auto app=cast<CGameManiaPlanet>(GetApp());
    if(!Ready(app) || app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame!="FrameMenuCustom" || app.MenuManager.MenuCustom_CurrentManiaApp !is boardOwner)return;
    DrawGallery();
}
#endif

#if MP4
[Setting name="Show the track loading screen"]
bool raceDesign=true;
uint raceNumber=0,launchAt=0,cardSince=0;
string raceUid="";
bool raceSeen=false,reportedRace=false;
void EndRaceUI(){
    raceNumber=launchAt=cardSince=0;
    raceUid="";
    raceSeen=reportedRace=false;
}
bool ShowCardBeforeLaunch(){
    if(!raceDesign || !boardPlay || pending=="" || pending!=OfficialFile(selected))return false;
    if(cardSince==0)cardSince=Time::Now;
    return Time::Now-cardSince<350;
}
void TrackLaunch(const string &in uid){
    raceUid=uid;raceNumber=selected;launchAt=Time::Now;
    raceSeen=reportedRace=false;
}
void DrawLoadingCard(){
    auto d=UI::GetBackgroundDrawList();
    vec4 dark=vec4(.045f,.045f,.055f,1),light=vec4(.98f,.99f,1,1),accent=light;
    d.AddRectFilled(vec4(0,0,Display::GetWidth(),Display::GetHeight()),dark);
    if(pictures[selected] !is null)d.AddImage(pictures[selected],Point(0,900),vec2(1600,-900)*sc);
    vec4 shade=vec4(.016f,.04f,.08f,.97f),glass=vec4(.016f,.04f,.08f,.08f);
    d.AddRectFilledMultiColor(Box(0,0,1600,900),shade,glass,glass,shade);
    d.AddRectFilledMultiColor(Box(0,390,1600,510),glass,glass,shade,shade);
    d.AddRectFilled(Box(160,107,4,76),light);
    d.AddText(Point(182,93),light,"Trackmania Turbo",small,60*sc);
    d.AddRectFilled(Box(160,204,532,1),vec4(1,1,1,.45f));
    d.AddRectFilled(Box(160,205,380,268),vec4(0,0,0,.45f));
    d.AddText(Point(185,226),light,envNames[viewEnv].SubStr(3).ToUpper()+"     /     "+tierNames[series].SubStr(3).ToUpper()+" SERIES",bold,17*sc);
    d.AddText(Point(177,238),light,Digits(selected),small,143*sc);
    d.AddText(Point(185,428),light,raceType,bold,17*sc);
    d.AddRectFilled(Box(160,687,1280,1),vec4(1,1,1,.32f));
    array<string> labels={"PERSONAL BEST","GOLD","RTM","STM"},times={best,gold,author,ClockText(superTime[selected-1])};
    for(int i=0;i<4;i++){
        d.AddText(Point(160+231*i,711),i==3?vec4(.08f,.94f,.86f,1):light,labels[i],bold,16*sc);
        d.AddText(Point(160+231*i,735),light,times[i],condensed,38*sc);
    }
    d.AddText(Point(622,782),light,"by "+rtmDriver,bold,16*sc);
    d.AddText(Point(853,782),light,stmDrivers[selected-1],bold,16*sc);
    d.AddText(Point(1270,733),accent,"LOADING",small,27*sc);
    for(uint i=0;i<3;i++)d.AddRectFilled(Box(1390+15*i,754,9,9),i==((Time::Now/170)%3)?accent:vec4(1,1,1,.32f));
}
void DrawRaceUI(CGameManiaPlanet@ app){
    if(!raceDesign || app is null || !InTurbo(app) || app.EditorBase !is null){EndRaceUI();return;}
    if(cardSince==0)return;
    float w=float(Display::GetWidth()),h=float(Display::GetHeight());
    if(w<320 || h<180)return;
    sc=Math::Min(w/1600.0f,h/900.0f);
    dx=(w-sc*1600)*.5f;dy=(h-sc*900)*.5f;
    if(app.ManiaPlanetScriptAPI is null || app.ManiaPlanetScriptAPI.ActiveContext_ManialinkBrowserDisplayed)return;
    if(!raceSeen && cardSince>0){
        if(app.ManiaPlanetScriptAPI.ActiveContext_ClassicDialogDisplayed || Time::Now-cardSince>45000){EndRaceUI();return;}
        if(raceNumber==0 || app.CurrentPlayground is null || app.RootMap is null || app.Operation_InProgress){
            if(pending=="" && (raceNumber==0 || (Time::Now-launchAt>1800 && Ready(app)))){EndRaceUI();return;}
            DrawLoadingCard();return;
        }
    }
    if(app.CurrentPlayground is null || app.RootMap is null){EndRaceUI();return;}
    if(app.RootMap.MapInfo is null || app.RootMap.MapInfo.MapUid!=raceUid){EndRaceUI();return;}
    auto ui=cast<CTrackManiaRaceInterface>(app.CurrentPlayground.Interface);
    if(ui is null)return;
    auto api=cast<CTmRaceInterfaceManialinkScripHandler>(ui.ManialinkScriptHandler);
    if(api !is null && api.Playground !is null && api.Playground.IsLoadingScreen && !raceSeen){DrawLoadingCard();return;}
    auto player=ui.UiPlayer0;
    if(player is null)return;
    raceSeen=true;cardSince=0;
    if(!reportedRace){
        print("Turbo race "+Digits(raceNumber)+" clock="+ui.RaceChrono0+" API="+(api !is null)+" UI="+(api !is null && api.UI !is null)+" ClientUI="+(api !is null && api.ClientUI !is null)+" checkpoints="+(api is null?-1:int(api.MapCheckpointPos.Length))+" finishes="+(api is null?-1:int(api.MapFinishLinePos.Length)));
        reportedRace=true;
    }
    EndRaceUI();
}
#endif

#if MP4
// Attach only to Solo sessions started by this gallery.
uint checkNextAt=0;
bool HasNextLayer(CGamePlaygroundUIConfigMgrScript@ mgr){
    if(mgr is null)return false;
    for(int i=int(mgr.UILayers.Length)-1;i>=0;i--){
        auto layer=mgr.UILayers[i];
        if(layer !is null && layer.AttachId=="TD_Next_07")return true;
    }
    return false;
}
string soloMap="";
uint soloNo=0,advanceTo=0,advanceAt=0;
bool AdvanceRequested(CGameManiaPlanet@ app){
    if(soloMap=="" || soloNo>=200 || app.CurrentPlayground is null || app.EditorBase !is null ||
       app.Operation_InProgress || app.RootMap is null || app.RootMap.MapInfo is null ||
       app.RootMap.MapInfo.MapUid!=soloMap || app.Network is null)return false;
    if(Time::Now-checkNextAt<100)return false;
    checkNextAt=Time::Now;
    if(app.PlaygroundScript !is null && HasNextLayer(app.PlaygroundScript.UIManager))return true;
    return HasNextLayer(app.Network.UIConfigMgr_Rules);
}
void SoloTick(CGameManiaPlanet@ app){
    if(app is null || !InTurbo(app)){soloMap="";advanceTo=0;return;}
    if(advanceTo==0 && AdvanceRequested(app)){
        advanceTo=soloNo+1;advanceAt=Time::Now;
        print("Turbo native next track "+Digits(advanceTo));
        app.BackToMainMenu();
        return;
    }
    if(!Ready(app))return;
    if(Time::Now-launchAt>2500)soloMap="";
    if(advanceTo==0)return;
    if(Time::Now-advanceAt>30000 || pending!="" || !useBoard || boardFailed){advanceTo=0;return;}
    if(board is null || !HasBoard() || !board.IsVisible || boardDirty || boardOwner is null ||
       app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame!="FrameMenuCustom")return;
    auto c=boardOwner.DataFileMgr.Campaign_Get(title);
    if(c is null || c.CampaignId!=title)return;
    uint n=advanceTo;advanceTo=0;
    auto m=OriginalInfo(c,n);
    if(m is null || !m.IsPlayable){print("Next map unavailable "+Digits(n));return;}
    selected=n;series=(n-1)/40;boardDirty=true;boardAction=50;
}
#endif

#if MP4
// PC STM benchmarks via dequubi/Turbo_Super_Solo, trackinfo.json at ab3af829, verified against Turbo Center PC times.
// RTMs always use the shipped map, including 187. No writes to campaign data.
array<uint> superTime={
    32256,34943,28387,25152,73910,28535,25184,19885,26316,71968,26473,26966,27208,17897,86125,26818,26832,22765,21062,66764,21531,24546,20681,18171,77028,21268,28558,30960,25843,67205,23653,22968,22956,25461,53548,23217,26778,17025,27616,72578,33051,36048,24993,29108,120998,35495,32415,29898,36885,90314,36556,29835,32994,35205,117235,30623,31206,36267,36985,106515,32918,29622,35104,32790,80172,29068,31418,35377,32702,123653,36177,26722,25726,34448,99589,33411,31181,28205,33905,108008,38893,38935,32018,44005,159170,43018,46947,39408,50568,176840,46835,41401,41475,43251,111587,44776,42972,45231,44838,140555,41622,44015,40278,49972,120671,42324,44638,37683,42772,144614,38052,41982,38335,47033,117402,44893,38321,41623,43591,109967,47733,41406,41237,41732,175337,62093,46802,58673,55450,170474,56763,53963,55965,55638,199010,51172,57908,56108,52851,178056,40934,38125,57123,58265,165998,47186,57283,55961,38975,170115,49993,40648,38020,46956,121901,43024,47192,41696,69210,172656,65130,49308,41487,69908,203013,70504,55993,54428,97178,121195,68698,57940,91104,51804,198681,93753,57396,85248,110975,105608,64440,55444,45348,71743,230435,89358,55472,105350,65156,99291,64588,54842,49046,51141,194061,61857,58548,43971,54698,63776
};
[Setting hidden]
uint trophyTheme=7;
uint Theme(){
    if(trophyTheme==0 || stats[5]!=200)return 0;
    return trophyTheme>=6 && stats[6]==200?6:5;
}
vec4 TrophyColor(float phase){
    if(Theme()==6)return MedalHue(float(Time::Now%60000)*.0010472f+phase);
    return vec4(.23f,1,.74f,1);
}
void TrophyTrim(){
    uint tier=Theme();
    if(tier==0)return;
    auto d=UI::GetBackgroundDrawList();
    for(int i=0;i<40;i++){
        float phase=float(i)*.15708f;
        vec4 c=TrophyColor(phase);
        d.AddRectFilled(Box(160+32*i,655,31,4),c);
        if(tier==6){
            float wave=14*Math::Sin(phase*3+float(Time::Now%60000)*.0020944f);
            d.AddRectFilled(Box(160+32*i,674,31,18+wave),c);
        }
    }
    d.AddText(Point(160,726),TrophyColor(1),tier==6?"PRISM   /   SUPER TRACKMASTER   200":"JADE   /   TRACKMASTER   200",condensed,24*sc);
}
bool showStats=false,statsDirty=true;
uint celebration=0,celebrationAt=0,shownTier=0;
array<uint> stats(70);
uint nearestTrack=0,nearestGap=0;
uint RankFor(CGameCtnChallengeInfo@ m,uint n){
    uint pb=m.BestTime;
    uint rank=uint(m.Medal);
    if(rank>5)rank=0;
    if(pb==0 || pb>=3600000)return rank;
    if(pb<=superTime[n-1])return 6;
    if(pb<=m.TMObjective_AuthorTime)return 5;
    if(pb<=m.TMObjective_GoldTime)return 4;
    if(pb<=m.TMObjective_SilverTime)return 3;
    if(pb<=m.TMObjective_BronzeTime)return 2;
    return 1;
}
void ReadStats(CGameCtnCampaign@ c){
    for(uint g=0;g<7;g++)gaps[g]=0;
    latestReport="";
    statsDirty=false;nearestTrack=0;nearestGap=3600000;
    for(uint j=0;j<stats.Length;j++)stats[j]=0;
    for(uint i=0;i<200;i++){
        auto m=OriginalInfo(c,i+1);
        if(m is null)continue;
        uint rank=RankFor(m,i+1);
        latestReport+=rank==6?"2":(rank==5?"1":"0");
        NoteGap(i,rank);
        for(uint k=1;k<=rank;k++){
            stats[k]++;
            stats[(1+i/40)*7+k]++;
            stats[(6+(i/10)%4)*7+k]++;
        }
        if(m.BestTime>superTime[i] && m.BestTime<3600000 && m.BestTime-superTime[i]<nearestGap){
            nearestTrack=i+1;nearestGap=m.BestTime-superTime[i];
        }
    }
    uint completed=stats[6]==200?6:(stats[5]==200?5:0);
    if(completed>shownTier){shownTier=completed;celebration=completed;celebrationAt=Time::Now;}
}
vec4 MedalHue(float phase){
    return vec4(.58f+.42f*Math::Sin(phase),.58f+.42f*Math::Sin(phase+2.094f),.58f+.42f*Math::Sin(phase+4.188f),1);
}
void DrawVictory(int hot){
    auto d=UI::GetBackgroundDrawList();
    bool full=celebration==6;
    float t=float(Time::Now-celebrationAt)*.001f;
    vec4 white=vec4(1,1,1,1),mint=vec4(.17f,.95f,.63f,1),ink=vec4(.012f,.022f,.055f,1);
    d.AddRectFilled(Box(0,0,1600,900),ink);
    // Each earned medal becomes one light in the tunnel.
    for(int i=199;i>=0;i--){
        float f=t*(full?.48f:.19f)+float(i)*.137f;
        f-=Math::Floor(f);
        float a=float(i)*2.39996f+t*(full?.65f:.14f);
        float radius=110+f*f*860;
        float size=3+f*f*16;
        vec4 color=full?MedalHue(a+t):mint;
        d.AddRectFilled(Box(800+Math::Cos(a)*radius,450+Math::Sin(a)*radius*.65f,size,size),color);
    }
    d.AddRectFilled(Box(0,290,1600,320),vec4(.012f,.022f,.055f,.93f));
    for(int i=0;i<200;i++){
        uint n=1+uint(i);
        int x=160+64*(i%20),y=89+36*(i/20);
        if(i>=100)y+=395;
        if(pictures[n] !is null && full)d.AddImage(pictures[n],Point(x,y+32),vec2(60,-32)*sc);
        else d.AddText(Point(x+11,y+2),full?MedalHue(t*2+i*.09f):mint,Digits(n),bold,17*sc);
    }
    d.AddText(Point(566,323),white,full?"200 / 200    SUPER TRACKMASTER":"200 / 200    TRACKMASTER",bold,26*sc);
    d.AddText(Point(full?400:442,365),full?MedalHue(t*2):mint,full?"YOU BROKE TURBO":"ALL TRACKS MASTERED",condensed,full?110*sc:79*sc);
    d.AddRectFilled(Box(670,520,260,58),hot==71?mint:white);
    d.AddText(Point(748,534),ink,"CONTINUE",bold,20*sc);
}
void DrawStats(int hot){
    auto d=UI::GetBackgroundDrawList();
    vec4 white=vec4(1,1,1,1),pale=vec4(.77f,.85f,.94f,1),dark=vec4(.018f,.035f,.06f,.92f);
    array<vec4> colors={pale,pale,vec4(1,.61f,.35f,1),vec4(.79f,.88f,1,1),vec4(1,.85f,.1f,1),vec4(.2f,.96f,.64f,1),vec4(.08f,.94f,.86f,1)};
    array<string> titles={"CAMPAIGN","FINISHED","BRONZE","SILVER","GOLD","RTM","STM"};
    d.AddText(Point(160,63),white,"Medal statistics",small,44*sc);
    d.AddText(Point(160,33),hot==70?white:pale,"<   CAMPAIGN",bold,16*sc);
    d.AddText(Point(925,87),pale,"Each column includes higher medals",bold,18*sc);
    d.AddRectFilled(Box(160,138,1280,52),dark);
    for(int k=0;k<7;k++)d.AddText(Point(k==0?184:404+171*(k-1),155),colors[k],titles[k],bold,16*sc);
    for(int r=0;r<10;r++){
        int y=192+47*r+(r>0?12:0)+(r>5?12:0);
        uint total=r==0?200:(r<6?40:50);
        string label="ALL TRACKS";
        if(r>0 && r<6)label=tierNames[r-1].SubStr(3).ToUpper();
        if(r>5)label=envNames[r-6].SubStr(3).ToUpper();
        d.AddRectFilled(Box(160,y,1280,45),r==0?dark:vec4(.02f,.04f,.08f,.76f));
        d.AddText(Point(184,y+10),white,label,condensed,22*sc);
        for(int k=1;k<=6;k++){
            uint count=stats[7*r+k];
            int x=404+171*(k-1);
            d.AddText(Point(x,y+9),count==total?colors[k]:white,""+count+" / "+total,bold,17*sc);
            d.AddRectFilled(Box(x,y+35,137,3),vec4(1,1,1,.12f));
            if(count>0)d.AddRectFilled(Box(x,y+35,137.0f*count/total,3),colors[k]);
        }
    }
    if(nearestTrack!=0){
        d.AddRectFilled(Box(160,707,584,60),hot==72?white:dark);
        d.AddText(Point(184,722),hot==72?dark:white,"CLOSEST STM    "+Digits(nearestTrack)+"     +"+ClockText(nearestGap),condensed,24*sc);
    }
    if(stats[5]==200){
        array<string> names={"FIVE FLAGS","SURVIVAL","TRACK 201"};
        for(int j=0;j<(stats[6]==200?3:1);j++){
            int x=j==0?755:(j==1?983:1210);
            d.AddRectFilled(Box(x,779,j==2?230:215,58),hot==76+j?white:dark);
            d.AddText(Point(x+18,792),hot==76+j?dark:colors[j==0?5:6],names[j],condensed,24*sc);
        }
        uint active=Theme();
        d.AddRectFilled(Box(160,779,584,58),hot==75?white:dark);
        string name=active==6?"PRISM":(active==5?"JADE":"ORIGINAL");
        d.AddText(Point(184,792),hot==75?dark:white,"CAMPAIGN THEME    /    "+name+"    >",condensed,24*sc);
    }
    for(int i=0;i<2;i++){
        int k=5+i,x=808+320*i;
        bool earned=stats[k]==200;
        d.AddRectFilled(Box(x,707,312,60),earned && hot==73+i?white:dark);
        d.AddText(Point(x+20,722),earned && hot==73+i?dark:colors[k],titles[k]+(earned?"   REPLAY REWARD":"   "+(200-stats[k])+" TO GO"),condensed,24*sc);
    }
}
#endif
#if MP4

CSystemFidFile@ FindStock(const string &in name,bool common){
    auto folder=common ? Fids::GetGameFolder("GameData/Scripts/") : Fids::GetFakeFolder("Titles");
    auto parts=(("")+name).ToLower().Split("/");
    for(uint j=0;j<parts.Length-1;j++){
        if(folder is null)return null;
        CSystemFidsFolder@ next;
        for(uint k=0;k<folder.Trees.Length;k++){
            auto s=cast<CSystemFidsFolder>(folder.Trees[k]);
            if(s !is null && string(s.DirName).ToLower()==parts[j]){@next=s;break;}
        }
        @folder=next;
    }
    if(folder is null)return null;
    for(uint j=0;j<folder.Leaves.Length;j++){
        auto a=cast<CSystemFidFile>(folder.Leaves[j]);
        if(a !is null && string(a.FileName).ToLower()==parts[parts.Length-1])return a;
    }
    return null;
}
const string lagoonMode="TrackMania/TDStock11.Script.txt";
[Setting name="Use the installed MP4 Single Map race UI when available"]
bool useLagoon=true;
bool lagoonReady=false, lagoonTried=false;
string stockFailure="";
string StockDigest(const string &in p) {
    if(!IO::FileExists(p))return "";
    IO::File f(p,IO::FileMode::Read);
    if(f.Size()==0||f.Size()>2097152){f.Close();return "";}
    uint n=f.Size();
    MemoryBuffer@ buf=f.Read(n);
    f.Close();
    buf.Seek(0);
    return Crypto::Sha256(buf.ReadToBase64(n)).ToLower();
}
string StockReceipt(){
    return IO::FromStorageFolder("lagoon03-"+Crypto::Sha256(IO::FromUserGameFolder("")+"|"+IO::FromAppFolder(""))+".txt");
}
void TrackStock(const string &in dst){
    IO::File log(StockReceipt(),IO::FileMode::Append);
    log.WriteLine(Crypto::Sha256(dst.ToLower()));
    log.Close();
}
void RemoveStockOne(const string &in records,const string &in path,const string &in hash){
    if(!records.Contains("\n"+Crypto::Sha256(path.ToLower())+"\n") || !IO::FileExists(path))return;
    if(StockDigest(path)!=hash){ print("Preserving changed MP4 mode component "+path);return; }
    IO::Delete(path);
}
void RemoveStock(){
    lagoonReady=false;
    lagoonTried=true;
    string records="\n"+ReadText(StockReceipt()).Replace("\r","")+"\n";
    if(records.Trim()=="")return;
        RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/Common/ManiascriptTools/Dump.Script.txt"),"b639e40a3ea8ddb9bd9a2d52f71e3b2ef6454a138103c1f98e294d53141cf67e");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/2DArrayCardBuilder.Script.txt"),"e73f9bfdabc7d43e7b681430d50bea6a55796c20009d3ef97226ea5b075ea236");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/MP4/TPLagoon/LibButton_Img.Script.txt"),"200339b5ce477057dac6ad8dcd501e588b7b6a466a5934b59569e01b357f3bdc");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/MP4/Common/Components/ListDisplayer/LBListDisplayer.Script.txt"),"f8575609c73a6a562567b492de2e457cf673594730a988eb870c3508c4783fee");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/MP4/Common/DesignManialinks.Script.txt"),"8e60d3e1b4941ed08587ae8b00daf068dc1d2d0b29692b99371bbe6d12170bcf");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt"),"d650250a65f7964e2527c544b691ee0e09eb608eb6a0abae2cfa5d1b709f2253");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt"),"6ad6e3f699992022c3b9abd4cca2af4a0bfff02e65d425feec5693c8dee9544c");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_PairingPad.Script.txt"),"35e86ba55e0a8da9cbb1eef8a94b5740797dd84b10e2246822ff689e702f7a10");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/SplitScreenLibManialinkCoef.Script.txt"),"76ec94ba9ab19bc0dceacf46723008dbb609a3bd91e1fc4982e42e766476438c");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Prompter2.Script.txt"),"3171892077c580a77cc2e36516ff4ef1090f2384a3b55749dc7d160cec94846c");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/HSVColors.Script.txt"),"db51e224b2881d3cf321bd60b455127c129b4fc2613b5098e28a1625c04d0332");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt"),"d4cbd2dc54b258ff5f291b1238f8323128385da4070b33aeb36aefa8c9451e7e");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_WorldRecord.Script.txt"),"ab7b0e56af867bea4e138d22ec67ca3af06a9f770aca49ab3e83bc9a9507429e");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_RecordCenter.Script.txt"),"d0388f4e9cda833865be247ac35fe72fa61d6c4361c3e264392b07ce8b11c28e");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_MenuAfterRace.Script.txt"),"6ab47074e519dbeb8936cfbde2c3b587b71e26d02a3d5f22f954dffdcdb4c0de");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_MenuStart.Script.txt"),"d7f45bf4eceeb943ec7a602657f34adbc59d0f3b1c462961f9eb963653f4c291");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_MedalSelection.Script.txt"),"9913af18c62003867138236dba27bdc6ac65466e42aada420a8535e6f64848d4");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt"),"cbba80a4c3b957c544adb3b619a7bcdb73266f46e3957245ffdb6c45ce579766");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt"),"692f405f18c1e951cf83268f5dd70540535bb8e498e611e5224bf4a7257494ea");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIButtonNamesPopup.Script.txt"),"997f408d035f93599d389508b73b832932e9a6fa17f72808083312fa69d3f999");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIRankMessage.Script.txt"),"435141f970c6af6c127018683a01435225078fcc288db9ccf89fdcff93b68cbd");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIPairingPads.Script.txt"),"fd5a00ecc949fa96c9b6880f50d71a833899f00c2bed00209ffd0aa602e22532");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIRewardScreens.Script.txt"),"f3fd47ce4c7f877778a52a402d4c5fdcbdee4dd1e59d4367f6c9a1e0c2126dca");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/UI.Script.txt"),"9c0bccdd909e4619fa8c9afc7150397999fb3be83efc1f9cd942da72f88159b8");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/Common/Core/Logger.Script.txt"),"f101824a89af9dafffa4d90f22534da8a56a0a79964e97d58cfc05990e317475");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt"),"31ec376ba7f2503af07937ba6dd528287d0762826efe4f76f59ff0015f69c672");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/Common/APIs/PlayerGroups.Script.txt"),"634c248329bf7a6cf6316134b0ed34f9586a01e41ae7eb4c642c0313a7a8d64b");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/UICampaign.Script.txt"),"5f2402ab3e792a67e5d034ebac39033600adc54ed5862fc306b580715613c4ef");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/UI/UISequences.Script.txt"),"44a2af96fdb1b7a9d2dd44d61019916d7c77ede678ec5ef53f0483f6df501293");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/Game.Script.txt"),"3db91ca50f16aa05a5719ce37e07e47bf117f40fa4c7559f731dda0961d3d7f0");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/Common/Components/ListDisplayer/ListDisplayerController_Ingame.Script.txt"),"62a0162cbd69b0318aa5e543e789f283f9b3ae9d2204493f1065be3d07a5b099");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/MP4/Common/SharedVariables.Script.txt"),"d8380dab9db4e05d8f5baba3fcc43235254df3a52e5bd6c50f4a457e4d96675a");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/MP4/Common/GlobalVariables.Script.txt"),"ef83d86569a22dfa8a7c696c6dd98708be76bcfd2416b93b38b8ef729b1f14af");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/RewardScreens.Script.txt"),"ea68cbc49507f88efab34340ff91212490cd9f36fc5c3aa0c55883fa4bde0797");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/FlavourText.Script.txt"),"90f98736c756005fcc3d786fee871b23c1f7110116fa18fa627cde555c683a50");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt"),"52cf499ddabfaf7ff004173119882d294eb4ef60ee73c6cce68e449b87205855");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/Medals.Script.txt"),"11b07825afaa959100d56e3c30722b3d82dcd7158279d332d256f022e1cdb2b7");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Libs/TrackMania/Ingame/Ghosts.Script.txt"),"a5582478b8271489885133ada5b2ae6b080e8a31a650683c7c4bccfd3f10602f");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Modes/TrackMania/ModeBase.Script.txt"),"7180ed3f647425b4f51916458c1ebd469f3829416c4d2c1fde356f3ae534e3af");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Libs/TDStock11/Modes/TrackMania/LocalTimeAttackBase2.Script.txt"),"76d3c9be9435aaa5e3c19000ac50d749028fa2634195ccfd4c3acfe505665326");
    yield();
    RemoveStockOne(records,IO::FromUserGameFolder("Scripts/Modes/TrackMania/TDStock11.Script.txt"),"629c47e0a73be7a759aeecddeabc9944d84ff4fecfc153f3c052bfa1c2496830");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/Arrow_v.dds"),"db1083fcab8a5b93aa59450a231f016435549af0386e910dd1f41b2bd6b3e4ec");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/Arrow.dds"),"bab8c15211729d1c418ea154630e056b185b4c8af10c9277fa8d5ef1adc648fd");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/Chrono.dds"),"7fc4db5e8360b02ddb239dba127a859c789fd918d46b4a7593b0cb7625cded21");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/FooterKMH.dds"),"5b2a709468740578bcecae9c6e18095c6da169fe3b4e242ae1aeeec57f93d6cd");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/FootLine_Distance.dds"),"9225658f343f46d348a14a0578c7f6f71a651431712a2b5f27888d72b3f1127f");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/FootLine_Laps.dds"),"567cb74430d0080fc6a54adc75f0dc12d3e045f342640c27c9f37a25fd761f0a");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/FootLine_RaceTime.dds"),"22f959919f2c3fbaa75389fea0a6723677aeea357b9fa8363c0889bce88d0017");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/Icon_Zone.dds"),"1b8f7e9158362ddfc4f29a088d75196c59aa2999e6d89546fb2f5584856096c6");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/Ingame_Medal.dds"),"d429c50ae6a1f0e8418bc3e13bc5e7fee63ffe043f8bee03a2fd87af2f4d748a");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/MedalButton2.dds"),"28ae058d96cba4653a01ef7109a64a49032edd7f12e7be7da3a518eea559ff98");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/MedalEmpty_Down.dds"),"e354b04a38794dc41cff19d5768456986b6513fd6bc8980e07a407098fc847b9");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/MedalEmpty_Up.dds"),"0af7994bfef457c1075c6e27e07dc4f92e82a0639da962c4a5fb946735db3b45");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/MedalEmpty.dds"),"74dc697fc28f297abe0a79b94f9fb0c42998e90b15c318326db807c45155d724");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/Modes/MultiLap.dds"),"c662c7f8e0c8c3a3d8572cdcf9540d9b46a9fc2f77eefaf0580c4273fc386bc1");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/Modes/Split_RankBG.dds"),"76524e5a6e464b1a56162fb0c862eb6600482814249e277e00db1dd0af124c35");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/NewSpeed-gauge1.dds"),"ebc2845a0e18366b2abcaf5059374b47d3a101bf449850faf996b1d84bf27579");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/NewSpeed-gauge2.dds"),"913737dc0d6091253712d811995eb4c4154812d4e9b5d45ae80b2293891cbca7");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/NewSpeed-gauge3.dds"),"3183fb3199dc65d10cedf1137e54aec77e9f84de90760080c3824bfe8d1607ac");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/QuadSelect.dds"),"43ef66dbc20a64c726bd94d5e78d9c6f4f66c301b148d24f2b9d4bd5fd274239");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/Reward_LeftBG.dds"),"6eb5c484ffa7b5f010ff778dcf8434a431a19d03d81ad2e5424eba340027632f");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/Reward_RightBG.dds"),"53b4e85e652ad14ab260d832817c61772f6a620025a5fced0a21ee0cb8b2d1a3");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/SpeedBarre.dds"),"4da3f0f11af8d63ce9da6d6ff3480ce4ebbca092e39abf60e963caf3ec58a884");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Ingame/SpeedGaugeBG2.dds"),"cb6342722a7f66f850aad5b90c633eb182115c09dbad3bcdceb0616750ede37a");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Menus/Achievements/Medal_Down.dds"),"79052f279847d256c22249812578467e0734bb29a1ad9a414288dfbf9995a03a");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Menus/Achievements/Medal_Up.dds"),"560a3abfe65ff9bf79f322f7df2a476569ee0ad0e3f7eb4a178a940e042b9643");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Menus/Achievements/Medal.dds"),"07e5f35dca5949fc6669788a730058aabbfa9358f500a487a70868c565cc3cf6");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Menus/Buttons/Button_Scroll_v.dds"),"d3bf11858c7417e0ebcaf3115a201b32c92b4fb52d70546ddd44b32cdc65c8b1");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Menus/Buttons/Checkbox_Open.dds"),"94f64d54dbb770c5e6a247b2644dbf8599212f4500728dc600e6531879ae8bdc");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Menus/Buttons/FlecheTri.dds"),"24361370c44f75daccade010f9e5225671bba142044cd09855fa70ebfbc32d4f");
    yield();
    RemoveStockOne(records,IO::FromAppFolder("GameData/Media/TNSLagoon03/Menus/Buttons/Global_Back.dds"),"9b85f1ba1da1270af4b01fc502422db10c8e7b2ca78f686c1bb81c23f024c4a5");
    IO::Delete(StockReceipt());
}
bool StockTitle(string id){
    return id=="TMLagoon@nadeo" || id=="TMCanyon@nadeo" || id=="TMValley@nadeo" ||
           id=="TMStadium@nadeo" || id=="TMAll@nadeo";
}
string StockSource(string key,string expected){
    array<string> roots={"GameData/","Titles/TMCanyon@nadeo/","Titles/TMStadium@nadeo/",
        "Titles/TMValley@nadeo/","Titles/TMLagoon@nadeo/","Titles/TMAll@nadeo/"};
    for(uint i=0;i<roots.Length;i++){
        string base=roots[i],path=base+key;
        string root=IO::FromDataFolder("Extract/"+base);
        string doubled=root+key+key.SubStr(key.LastIndexOf("/")+1);
        string file=IO::FileExists(doubled)?doubled:FindExisting(root,key);
        if(file==""){
            CSystemFidFile@ fid;
            if(i==0)@fid=Fids::GetGame(path);
            else @fid=FindStock(path.SubStr(7),false);
            if(fid is null || fid.ByteSize==0 || fid.ByteSize>2097152 ||
               Fids::GetFullPath(fid).Replace("\\","/").ToLower()!=path.ToLower())continue;
            if(!Fids::Extract(fid,false))continue;
            file=IO::FileExists(doubled)?doubled:FindExisting(root,key);
        }
        if(file!="" && StockDigest(file)==expected)return file;
    }
    return "";
}
bool StockFile(const string &in name,const string &in rel,const string &in expected,const string &in result,const string &in edits) {
    auto app=cast<CGameManiaPlanet>(GetApp());
    stockFailure=name;
    if(app is null || app.CurrentPlayground !is null || app.EditorBase !is null || app.Operation_InProgress)return false;
    string dst=IO::FromUserGameFolder("Scripts/"+rel);
    if(IO::FileExists(dst))return StockDigest(dst)==result;
    string tmp=dst+".tns-part";
    if(IO::FolderExists(dst)||IO::FileExists(tmp)||IO::FolderExists(tmp))return false;
    string file=StockSource("Scripts/"+name,expected);
    if(file=="")return false;
    IO::File input(file,IO::FileMode::Read);
    string src=input.ReadToEnd();
    input.Close();
    if(edits!=""){
        auto rules=edits.Split(";");
        for(uint j=0;j<rules.Length;j++){
            auto r=rules[j].Split("|");
            if(r.Length!=2)return false;
            src=src.Replace('"'+r[0]+'"','"'+r[1]+'"');
        }
    }
    src=src.Replace("file://Media/MEDIABROWSER_HiddenResources/Common/Images/","file://Media/TNSLagoon03/");
    if(name.EndsWith("/LB_MenuStart.Script.txt")){
                src=src.Replace("if(Solo_GiveUpIsPossible)","if(True)");
        src=src.Replace("if(Solo_NextTrackIsPossible)\n","if(Map.MapInfo.MapUid != \"jV1HYr_Vp3uijy8jgaC5TkHkRs\")\n");
        src=src.Replace("if(Solo_NextTrackIsPossible) LabelMedals","if({{{Index_NextTrack}}} >= 0) LabelMedals");
        src=src.Replace("Button_NextTrack();","declare netwrite Integer Net_PlayerHasGiveUpUpdate for UI; Net_PlayerHasGiveUpUpdate = -16307; CloseInGameMenu(CMlScriptIngame::EInGameMenuResult::Resume);");
    }
    if(name.EndsWith("/UICampaign.Script.txt")){
        src=src.Replace("if(Pre_PlayerHasGiveUpUpdate != Net_PlayerHasGiveUpUpdate)","if(Net_PlayerHasGiveUpUpdate == -16307 && Pre_PlayerHasGiveUpUpdate != Net_PlayerHasGiveUpUpdate) { declare TDLayer <=> UIManager.UILayerCreate(); TDLayer.AttachId = \"TD_Next_07\"; } if(Pre_PlayerHasGiveUpUpdate != Net_PlayerHasGiveUpUpdate)");
    }
    if(name.EndsWith("/LB_MedalSelection.Script.txt")){
        src=src.Replace("Net_MedalChosen = MedalChosen[G_ButtonFocus];","declare Integer TDChoice for LocalUser; declare Integer TDSTM for LocalUser; declare Text TDUID for LocalUser; TDChoice = G_ButtonFocus; TDSTM = {{{TDGoal}}}; TDUID = Map.MapInfo.MapUid; Net_MedalChosen = MedalChosen[G_ButtonFocus];");
        src=src.Replace("if(Solo_ChallengeAuthorIsPossible) Count_InstancesY += 1;","Count_InstancesY += 2;\ndeclare Integer TDGoal = -1; declare Text TDTime = \"--:--.---\";\nif(Map.MapInfo.MapUid == \"rdClvxHy8JgOjrNrEbK4X5Jj7V\") { TDTime = \"0:32.256\"; TDGoal = 32256; }\nif(Map.MapInfo.MapUid == \"4pQoOddIpzHQdtVNLcK3tvNvbo7\") { TDTime = \"0:34.943\"; TDGoal = 34943; }\nif(Map.MapInfo.MapUid == \"GxU3iOGT7Smt_Zs77TZoL8rCCa8\") { TDTime = \"0:28.387\"; TDGoal = 28387; }\nif(Map.MapInfo.MapUid == \"8sHSwzzzjNRUCH5w8T94sUfPZre\") { TDTime = \"0:25.152\"; TDGoal = 25152; }\nif(Map.MapInfo.MapUid == \"7HR4Rv5hCUnOtrtuKSmVy67bcJ0\") { TDTime = \"1:13.910\"; TDGoal = 73910; }\nif(Map.MapInfo.MapUid == \"_yG041avqwhMvYr7BptqG_o4ZE6\") { TDTime = \"0:28.535\"; TDGoal = 28535; }\nif(Map.MapInfo.MapUid == \"rlHkbV9pSPBccx1z1HVk5DwrMri\") { TDTime = \"0:25.184\"; TDGoal = 25184; }\nif(Map.MapInfo.MapUid == \"8M0gG9tU4iabde3J3prTbyM4wn7\") { TDTime = \"0:19.885\"; TDGoal = 19885; }\nif(Map.MapInfo.MapUid == \"UPo3szSC7VUHvBQMPcaLA8P0nMl\") { TDTime = \"0:26.316\"; TDGoal = 26316; }\nif(Map.MapInfo.MapUid == \"6Fy5gErdHMLqZLvHQj88L6XieVl\") { TDTime = \"1:11.968\"; TDGoal = 71968; }\nif(Map.MapInfo.MapUid == \"eCcrPpKsfMIwzKk0MQc7BBUBot4\") { TDTime = \"0:26.473\"; TDGoal = 26473; }\nif(Map.MapInfo.MapUid == \"UZ548IRpA1wX5Tf6Age9mnxg1Gm\") { TDTime = \"0:26.966\"; TDGoal = 26966; }\nif(Map.MapInfo.MapUid == \"SJfPiBMcAZh3BQyZ39SrjzEjz61\") { TDTime = \"0:27.208\"; TDGoal = 27208; }\nif(Map.MapInfo.MapUid == \"1vVNEWkhaxf6Pbd4IkgWTYimIc0\") { TDTime = \"0:17.897\"; TDGoal = 17897; }\nif(Map.MapInfo.MapUid == \"H5ifnHfyB89K_bdSQQMLH8iAEDb\") { TDTime = \"1:26.125\"; TDGoal = 86125; }\nif(Map.MapInfo.MapUid == \"f22AD7faeO4y9m_uoORV0AwKzag\") { TDTime = \"0:26.818\"; TDGoal = 26818; }\nif(Map.MapInfo.MapUid == \"Qw7um9iQoXs1gcd6p6yyzdELwCm\") { TDTime = \"0:26.832\"; TDGoal = 26832; }\nif(Map.MapInfo.MapUid == \"6uDWp2IKnHQFAyNDlqZR5N_dlQm\") { TDTime = \"0:22.765\"; TDGoal = 22765; }\nif(Map.MapInfo.MapUid == \"5ocjGecH6ndTR19tsz_SoH29gXf\") { TDTime = \"0:21.062\"; TDGoal = 21062; }\nif(Map.MapInfo.MapUid == \"UtnxtiGizDCVzfJP_392mfQ7mrc\") { TDTime = \"1:06.764\"; TDGoal = 66764; }\nif(Map.MapInfo.MapUid == \"bjEvsdH1evcZyToEhqc2KVg0eoa\") { TDTime = \"0:21.531\"; TDGoal = 21531; }\nif(Map.MapInfo.MapUid == \"4kJi4x9PTLAdiqM4fCfXPPB8sGg\") { TDTime = \"0:24.546\"; TDGoal = 24546; }\nif(Map.MapInfo.MapUid == \"k_ldRH_nhe3CoUnV1ZhJLFdZk0i\") { TDTime = \"0:20.681\"; TDGoal = 20681; }\nif(Map.MapInfo.MapUid == \"kuHckbBtz9V358dR3CzpP4hCqZ0\") { TDTime = \"0:18.171\"; TDGoal = 18171; }\nif(Map.MapInfo.MapUid == \"9M8RyJrtVjDL3lXiK5NG530nXS6\") { TDTime = \"1:17.028\"; TDGoal = 77028; }\nif(Map.MapInfo.MapUid == \"5sWBvjJfKr5IvtC5RWaSv8okTwe\") { TDTime = \"0:21.268\"; TDGoal = 21268; }\nif(Map.MapInfo.MapUid == \"LpCyy9zinSGoReEUoyuEFKTWZ8e\") { TDTime = \"0:28.558\"; TDGoal = 28558; }\nif(Map.MapInfo.MapUid == \"sCQNGGQsH7IskJ5hzbLTqvOdJ48\") { TDTime = \"0:30.960\"; TDGoal = 30960; }\nif(Map.MapInfo.MapUid == \"HVgVpwJhQCpDk5h0moWcx8R0Shl\") { TDTime = \"0:25.843\"; TDGoal = 25843; }\nif(Map.MapInfo.MapUid == \"Js4o1rScWjD2PQlUaABFLeUrbj8\") { TDTime = \"1:07.205\"; TDGoal = 67205; }\nif(Map.MapInfo.MapUid == \"xcisw1p_aa6M5Tmp8uFcf3hHsph\") { TDTime = \"0:23.653\"; TDGoal = 23653; }\nif(Map.MapInfo.MapUid == \"fDjbGVcMUxVtCREIsQ_tP6Cf8Yb\") { TDTime = \"0:22.968\"; TDGoal = 22968; }\nif(Map.MapInfo.MapUid == \"henG2rvwIqldWA5xUXslzHqPNx2\") { TDTime = \"0:22.956\"; TDGoal = 22956; }\nif(Map.MapInfo.MapUid == \"rxidB0ge8VfpNAzPw_Em2yU3Qz2\") { TDTime = \"0:25.461\"; TDGoal = 25461; }\nif(Map.MapInfo.MapUid == \"s6L92Rb0swZ3Pp_URZybJu7OS6a\") { TDTime = \"0:53.548\"; TDGoal = 53548; }\nif(Map.MapInfo.MapUid == \"0ykfSU0GfbpTQKiOcPjn6oWu73i\") { TDTime = \"0:23.217\"; TDGoal = 23217; }\nif(Map.MapInfo.MapUid == \"AyDRoCpQz0yOpM_JstgHUgtKkx4\") { TDTime = \"0:26.778\"; TDGoal = 26778; }\nif(Map.MapInfo.MapUid == \"Go_VlGNc_jz0cBLbFh4pwQEDIF9\") { TDTime = \"0:17.025\"; TDGoal = 17025; }\nif(Map.MapInfo.MapUid == \"XJWjiRyWxaxq5kvFBSCSxy7D36k\") { TDTime = \"0:27.616\"; TDGoal = 27616; }\nif(Map.MapInfo.MapUid == \"ktePhBgAaIRi5zle_D1tH9bF3el\") { TDTime = \"1:12.578\"; TDGoal = 72578; }\nif(Map.MapInfo.MapUid == \"XUuBzeBgKAx0m6MMstYeTuWZGdb\") { TDTime = \"0:33.051\"; TDGoal = 33051; }\nif(Map.MapInfo.MapUid == \"JxiYDFatjzBr808xEJ65_HnPeG0\") { TDTime = \"0:36.048\"; TDGoal = 36048; }\nif(Map.MapInfo.MapUid == \"AcMRh6x4gYXUXaIb9CDnnER6tVg\") { TDTime = \"0:24.993\"; TDGoal = 24993; }\nif(Map.MapInfo.MapUid == \"xLiIcdqfeDD0uFdt3GeggXEOkuj\") { TDTime = \"0:29.108\"; TDGoal = 29108; }\nif(Map.MapInfo.MapUid == \"rLLj3npQ1D1cEMXZWbfXISizwJ4\") { TDTime = \"2:00.998\"; TDGoal = 120998; }\nif(Map.MapInfo.MapUid == \"NrppF0G4ENEI9_2V627dPZb0Ii6\") { TDTime = \"0:35.495\"; TDGoal = 35495; }\nif(Map.MapInfo.MapUid == \"RiJpMl2LotrqAO7IjGmIY2BOKHc\") { TDTime = \"0:32.415\"; TDGoal = 32415; }\nif(Map.MapInfo.MapUid == \"8TyNQa52fxTJqu2_fW8OEWsxyrj\") { TDTime = \"0:29.898\"; TDGoal = 29898; }\nif(Map.MapInfo.MapUid == \"KmIiEIrVpxz7vTwQH7HYiXzpd0e\") { TDTime = \"0:36.885\"; TDGoal = 36885; }\nif(Map.MapInfo.MapUid == \"jupNQq_K0bdHpApmLTv0wXfbPU4\") { TDTime = \"1:30.314\"; TDGoal = 90314; }\nif(Map.MapInfo.MapUid == \"s6dFCATJeTorAgaGx1GsAw87w7h\") { TDTime = \"0:36.556\"; TDGoal = 36556; }\nif(Map.MapInfo.MapUid == \"qqO6v0Rvm81uUkEjgxBwLKe2V4b\") { TDTime = \"0:29.835\"; TDGoal = 29835; }\nif(Map.MapInfo.MapUid == \"Y10UpwaCJveiJ5z9I0gf9Uezsff\") { TDTime = \"0:32.994\"; TDGoal = 32994; }\nif(Map.MapInfo.MapUid == \"p3W9LavGCme1yzu59V41sCrNRUa\") { TDTime = \"0:35.205\"; TDGoal = 35205; }\nif(Map.MapInfo.MapUid == \"W3jwefo33f3pBomGJCBaARYp1sj\") { TDTime = \"1:57.235\"; TDGoal = 117235; }\nif(Map.MapInfo.MapUid == \"I8rEh72b5HUhz8i2KFZIQ8mFdbk\") { TDTime = \"0:30.623\"; TDGoal = 30623; }\nif(Map.MapInfo.MapUid == \"xmKHAzTZ8HjrYvfmtU7erV0IBzc\") { TDTime = \"0:31.206\"; TDGoal = 31206; }\nif(Map.MapInfo.MapUid == \"IRmdgd5tv7BTt8rE5t8RylH5gnh\") { TDTime = \"0:36.267\"; TDGoal = 36267; }\nif(Map.MapInfo.MapUid == \"68CLItIO8_sqVsnl7qT5xG9Igra\") { TDTime = \"0:36.985\"; TDGoal = 36985; }\nif(Map.MapInfo.MapUid == \"cMk5cGK5_nt_FNWBhHLbvioBKg7\") { TDTime = \"1:46.515\"; TDGoal = 106515; }\nif(Map.MapInfo.MapUid == \"YK2ztzDHWI9qpOONtiLVLZPhqef\") { TDTime = \"0:32.918\"; TDGoal = 32918; }\nif(Map.MapInfo.MapUid == \"phd2Q9GmnZq69LW2YiJp6MpzkNa\") { TDTime = \"0:29.622\"; TDGoal = 29622; }\nif(Map.MapInfo.MapUid == \"0zHGaeC58PL1ksbwdORokdfm0I\") { TDTime = \"0:35.104\"; TDGoal = 35104; }\nif(Map.MapInfo.MapUid == \"VXVtXk7dtIaRt54XtKWHcoBWyR3\") { TDTime = \"0:32.790\"; TDGoal = 32790; }\nif(Map.MapInfo.MapUid == \"GxzE7f6ypuEPBtP6tDPg5qS5o_6\") { TDTime = \"1:20.172\"; TDGoal = 80172; }\nif(Map.MapInfo.MapUid == \"2WigIMH1hGIJVnIWvfp9sT1UhJl\") { TDTime = \"0:29.068\"; TDGoal = 29068; }\nif(Map.MapInfo.MapUid == \"TH0qjFPePDYjz3TT057I_JFUhm7\") { TDTime = \"0:31.418\"; TDGoal = 31418; }\nif(Map.MapInfo.MapUid == \"thzM84G2xoepxyFXhfb5VmfDIB8\") { TDTime = \"0:35.377\"; TDGoal = 35377; }\nif(Map.MapInfo.MapUid == \"jawsnMJtJHjgZN4YOlZuaBrRbke\") { TDTime = \"0:32.702\"; TDGoal = 32702; }\nif(Map.MapInfo.MapUid == \"s5Uu8nrmePxGLkrVkU8TL8uTI63\") { TDTime = \"2:03.653\"; TDGoal = 123653; }\nif(Map.MapInfo.MapUid == \"ncYEHjNezVgxx9DZp8DSrckBlH2\") { TDTime = \"0:36.177\"; TDGoal = 36177; }\nif(Map.MapInfo.MapUid == \"gKf0qZfMpc8Cd3ZxCVgzBmjGtM3\") { TDTime = \"0:26.722\"; TDGoal = 26722; }\nif(Map.MapInfo.MapUid == \"LsPtRMnE_Or73URMNncjoO2mgjd\") { TDTime = \"0:25.726\"; TDGoal = 25726; }\nif(Map.MapInfo.MapUid == \"BnAOBU_K39tq5htTW3ZgT3BMuIb\") { TDTime = \"0:34.448\"; TDGoal = 34448; }\nif(Map.MapInfo.MapUid == \"2QTNxKnWoZAF7s_8_575laDM9X0\") { TDTime = \"1:39.589\"; TDGoal = 99589; }\nif(Map.MapInfo.MapUid == \"Vkvy2fdI2uKPORxZc9G6xJk8i0f\") { TDTime = \"0:33.411\"; TDGoal = 33411; }\nif(Map.MapInfo.MapUid == \"IKqb2swC6CcHFVatZHrgFDNl_X6\") { TDTime = \"0:31.181\"; TDGoal = 31181; }\nif(Map.MapInfo.MapUid == \"9hHto2CJxyJnJyzPNrRpzdxw4Z9\") { TDTime = \"0:28.205\"; TDGoal = 28205; }\nif(Map.MapInfo.MapUid == \"VezskkwkOd3v3hdmIsTPLHxRqJ5\") { TDTime = \"0:33.905\"; TDGoal = 33905; }\nif(Map.MapInfo.MapUid == \"W5yu8oAEW4mGHyTw43lSBNPH4pi\") { TDTime = \"1:48.008\"; TDGoal = 108008; }\nif(Map.MapInfo.MapUid == \"9iktGoDZvhqgc_iYLcr9Kkx8E26\") { TDTime = \"0:38.893\"; TDGoal = 38893; }\nif(Map.MapInfo.MapUid == \"EcChHIU2xYtOssAfnDF_spESSj0\") { TDTime = \"0:38.935\"; TDGoal = 38935; }\nif(Map.MapInfo.MapUid == \"25DU78NJvWNDoGL1UDCFhah3NIh\") { TDTime = \"0:32.018\"; TDGoal = 32018; }\nif(Map.MapInfo.MapUid == \"NpN_t0M_LwwXu8vDpXDO1QlPmC8\") { TDTime = \"0:44.005\"; TDGoal = 44005; }\nif(Map.MapInfo.MapUid == \"2HfsNUIdzA2guwQNaB7iSLrfl4n\") { TDTime = \"2:39.170\"; TDGoal = 159170; }\nif(Map.MapInfo.MapUid == \"_EgvFFkMj9gCeQ1QbxXuRK41ymb\") { TDTime = \"0:43.018\"; TDGoal = 43018; }\nif(Map.MapInfo.MapUid == \"otZWINTIlOi8BvYd_AzSJuF9IJi\") { TDTime = \"0:46.947\"; TDGoal = 46947; }\nif(Map.MapInfo.MapUid == \"hnba3puzPxrQUojy6yx4szecsRf\") { TDTime = \"0:39.408\"; TDGoal = 39408; }\nif(Map.MapInfo.MapUid == \"9ikInR9LycTjz5zc7XcI19RzhTj\") { TDTime = \"0:50.568\"; TDGoal = 50568; }\nif(Map.MapInfo.MapUid == \"aF7sHBuQQJu4rlura8233lPeCS\") { TDTime = \"2:56.840\"; TDGoal = 176840; }\nif(Map.MapInfo.MapUid == \"pi6_xX462vMw9fgGYh2wL3W1_39\") { TDTime = \"0:46.835\"; TDGoal = 46835; }\nif(Map.MapInfo.MapUid == \"aLoHM7GbsVUvHnqda_4_MKGlZK8\") { TDTime = \"0:41.401\"; TDGoal = 41401; }\nif(Map.MapInfo.MapUid == \"2Cv5wxzkKW4MFnF3RmxHiV7Iv4n\") { TDTime = \"0:41.475\"; TDGoal = 41475; }\nif(Map.MapInfo.MapUid == \"KyjT3_e9DsTPYUUnF3COxzIXNB\") { TDTime = \"0:43.251\"; TDGoal = 43251; }\nif(Map.MapInfo.MapUid == \"VMd5bbXY58N3fm_WwHJor4iNTb1\") { TDTime = \"1:51.587\"; TDGoal = 111587; }\nif(Map.MapInfo.MapUid == \"PAgMsWjqkZaNw91Rnu6WuvNt462\") { TDTime = \"0:44.776\"; TDGoal = 44776; }\nif(Map.MapInfo.MapUid == \"aOpJSZ9Yoxh13tEjXzyKax4UAQ5\") { TDTime = \"0:42.972\"; TDGoal = 42972; }\nif(Map.MapInfo.MapUid == \"CboRVghJtzOcAgjUfXRF1w7vKbj\") { TDTime = \"0:45.231\"; TDGoal = 45231; }\nif(Map.MapInfo.MapUid == \"iY1GWl69R9BssG64t5tyNG0FtR8\") { TDTime = \"0:44.838\"; TDGoal = 44838; }\nif(Map.MapInfo.MapUid == \"VnA7wB11l7UjWYZ5uZGkuNK1_d5\") { TDTime = \"2:20.555\"; TDGoal = 140555; }\nif(Map.MapInfo.MapUid == \"TDQAaKRbvHzDx4ZmgjWre5v9nke\") { TDTime = \"0:41.622\"; TDGoal = 41622; }\nif(Map.MapInfo.MapUid == \"qKsesW_pHxeyjJcmksW9lp_YSFk\") { TDTime = \"0:44.015\"; TDGoal = 44015; }\nif(Map.MapInfo.MapUid == \"eEzasoebsyEdq3_o9PHhCMXT3p5\") { TDTime = \"0:40.278\"; TDGoal = 40278; }\nif(Map.MapInfo.MapUid == \"UqclUkIC1ITaOyKj4JdwBEJod1d\") { TDTime = \"0:49.972\"; TDGoal = 49972; }\nif(Map.MapInfo.MapUid == \"Ye_5gMpzhv9hG9j2a4E6EKmTbq5\") { TDTime = \"2:00.671\"; TDGoal = 120671; }\nif(Map.MapInfo.MapUid == \"FS0m32BradjHWWbKkLdHpX7YVkm\") { TDTime = \"0:42.324\"; TDGoal = 42324; }\nif(Map.MapInfo.MapUid == \"AciwOlVsLPm7j_y4cr17cJw1yfh\") { TDTime = \"0:44.638\"; TDGoal = 44638; }\nif(Map.MapInfo.MapUid == \"Zq4c6rhDBY9RjOj0k5lVQSQRH7i\") { TDTime = \"0:37.683\"; TDGoal = 37683; }\nif(Map.MapInfo.MapUid == \"oCAbM52wUJDdkvRax1Xs8RJXawa\") { TDTime = \"0:42.772\"; TDGoal = 42772; }\nif(Map.MapInfo.MapUid == \"Q2a4rGOTCBy6_EdbY4mz7nEEKsb\") { TDTime = \"2:24.614\"; TDGoal = 144614; }\nif(Map.MapInfo.MapUid == \"WfjkN4bMFIYLRzXiQ6KCKsqG8T8\") { TDTime = \"0:38.052\"; TDGoal = 38052; }\nif(Map.MapInfo.MapUid == \"dKbIOFSXb9lUAPP0CnadyOzvBN8\") { TDTime = \"0:41.982\"; TDGoal = 41982; }\nif(Map.MapInfo.MapUid == \"7EGpoJtHofcOpM39m0fAa4oucA3\") { TDTime = \"0:38.335\"; TDGoal = 38335; }\nif(Map.MapInfo.MapUid == \"kyNTF8rUiawHEdr0QDhGC5b_ldb\") { TDTime = \"0:47.033\"; TDGoal = 47033; }\nif(Map.MapInfo.MapUid == \"7BiKpnhW7BgNNucDgIAnFighkFa\") { TDTime = \"1:57.402\"; TDGoal = 117402; }\nif(Map.MapInfo.MapUid == \"09AzYGtROh3KKMGwgwP2kCDIgam\") { TDTime = \"0:44.893\"; TDGoal = 44893; }\nif(Map.MapInfo.MapUid == \"CMPwpo6HyuVQF_Gc6XsTm9bckJl\") { TDTime = \"0:38.321\"; TDGoal = 38321; }\nif(Map.MapInfo.MapUid == \"vRgJ2dDyan8TWsZ_S9hSj6Ec43k\") { TDTime = \"0:41.623\"; TDGoal = 41623; }\nif(Map.MapInfo.MapUid == \"_6xGeek0C7AI1LwKjwK1BpTIbKb\") { TDTime = \"0:43.591\"; TDGoal = 43591; }\nif(Map.MapInfo.MapUid == \"W4iaUP7IyYxcbDOjSXYVjs9On5g\") { TDTime = \"1:49.967\"; TDGoal = 109967; }\nif(Map.MapInfo.MapUid == \"tKBMYOyD3Rapb8RDlJYdpx8APn4\") { TDTime = \"0:47.733\"; TDGoal = 47733; }\nif(Map.MapInfo.MapUid == \"1R0bP4J39jbsO8gNlY3FdLUCcF7\") { TDTime = \"0:41.406\"; TDGoal = 41406; }\nif(Map.MapInfo.MapUid == \"6kdKGzEKMWr5WxzHWalcMIxluxc\") { TDTime = \"0:41.237\"; TDGoal = 41237; }\nif(Map.MapInfo.MapUid == \"jAAKFqE6TaWBEs46CxPrRIUxoVb\") { TDTime = \"0:41.732\"; TDGoal = 41732; }\nif(Map.MapInfo.MapUid == \"Xs9DrZBjJRBJxB0u3A6r2oBZFI2\") { TDTime = \"2:55.337\"; TDGoal = 175337; }\nif(Map.MapInfo.MapUid == \"M6nANSdZpC4vw4g0gycc_S0AWsg\") { TDTime = \"1:02.093\"; TDGoal = 62093; }\nif(Map.MapInfo.MapUid == \"j5zlqFpy8Lown4u0nNc6SwJd8Ic\") { TDTime = \"0:46.802\"; TDGoal = 46802; }\nif(Map.MapInfo.MapUid == \"v_s57SqzQsCA12W5zobKGE4EQRj\") { TDTime = \"0:58.673\"; TDGoal = 58673; }\nif(Map.MapInfo.MapUid == \"HO_Zz7870O01sZAlJHzEsEwuXDi\") { TDTime = \"0:55.450\"; TDGoal = 55450; }\nif(Map.MapInfo.MapUid == \"2YGj98HUSuraSUO9Mvkn5WxIIea\") { TDTime = \"2:50.474\"; TDGoal = 170474; }\nif(Map.MapInfo.MapUid == \"95GEEYvptuvUUeB80veyvItKFkm\") { TDTime = \"0:56.763\"; TDGoal = 56763; }\nif(Map.MapInfo.MapUid == \"HVJkqdqkiCO6H6R_bDBm86Ndyog\") { TDTime = \"0:53.963\"; TDGoal = 53963; }\nif(Map.MapInfo.MapUid == \"IQDPlWiPHbYfoH7LpU7j3qw16hg\") { TDTime = \"0:55.965\"; TDGoal = 55965; }\nif(Map.MapInfo.MapUid == \"7X_JzSrO96GImIpjyacthDRymok\") { TDTime = \"0:55.638\"; TDGoal = 55638; }\nif(Map.MapInfo.MapUid == \"N7Ex1NP45Q6cBD_NYkfzSf7X0sl\") { TDTime = \"3:19.010\"; TDGoal = 199010; }\nif(Map.MapInfo.MapUid == \"7HP1tdkXl8ZMLGzw3csSkLVCsni\") { TDTime = \"0:51.172\"; TDGoal = 51172; }\nif(Map.MapInfo.MapUid == \"GZaxZgUMMRkj7VNnSetTPp4ccTk\") { TDTime = \"0:57.908\"; TDGoal = 57908; }\nif(Map.MapInfo.MapUid == \"Xr_g62st9RYzdspFFBU_upTg3Yh\") { TDTime = \"0:56.108\"; TDGoal = 56108; }\nif(Map.MapInfo.MapUid == \"I6Po_3kuiSpwoihp30JLERM5B9g\") { TDTime = \"0:52.851\"; TDGoal = 52851; }\nif(Map.MapInfo.MapUid == \"3SHnlC14e5tS_bA7RWvqawear_e\") { TDTime = \"2:58.056\"; TDGoal = 178056; }\nif(Map.MapInfo.MapUid == \"sMUGuODgGHV34seWn_kD5EUcs2c\") { TDTime = \"0:40.934\"; TDGoal = 40934; }\nif(Map.MapInfo.MapUid == \"rig31CU2M3VKnLPiq1C4I85zPkc\") { TDTime = \"0:38.125\"; TDGoal = 38125; }\nif(Map.MapInfo.MapUid == \"AbgK02nTIcpUcsN0JSOxDRPUCGk\") { TDTime = \"0:57.123\"; TDGoal = 57123; }\nif(Map.MapInfo.MapUid == \"lKGP2Ww2uZpI_xBZH5gyHYYgzX8\") { TDTime = \"0:58.265\"; TDGoal = 58265; }\nif(Map.MapInfo.MapUid == \"GZ26lCDCvjgBRj6d_ANl4fE5Iqf\") { TDTime = \"2:45.998\"; TDGoal = 165998; }\nif(Map.MapInfo.MapUid == \"1J_nideio5QbS3MbCVR8_yiDEK4\") { TDTime = \"0:47.186\"; TDGoal = 47186; }\nif(Map.MapInfo.MapUid == \"LRW7aJL2ZnupWCQfaGKBHCycbFh\") { TDTime = \"0:57.283\"; TDGoal = 57283; }\nif(Map.MapInfo.MapUid == \"j_YiZs_L0T9BXoIs1hLggtQCff\") { TDTime = \"0:55.961\"; TDGoal = 55961; }\nif(Map.MapInfo.MapUid == \"FxN8Yy1CHKMCmrNeGrELTVYJ2Vd\") { TDTime = \"0:38.975\"; TDGoal = 38975; }\nif(Map.MapInfo.MapUid == \"oqrrUzNlc3S6wz90XIt7qUl9282\") { TDTime = \"2:50.115\"; TDGoal = 170115; }\nif(Map.MapInfo.MapUid == \"OnGXOutJa6qgUs9HUt2lieWuqSd\") { TDTime = \"0:49.993\"; TDGoal = 49993; }\nif(Map.MapInfo.MapUid == \"CA3gAh1GsPIiiYjX7WpkSSXVdH2\") { TDTime = \"0:40.648\"; TDGoal = 40648; }\nif(Map.MapInfo.MapUid == \"xypQ7MiV05aoZYT1vL0iPCoEeWb\") { TDTime = \"0:38.020\"; TDGoal = 38020; }\nif(Map.MapInfo.MapUid == \"bM8rh9VI1pbXEek3x97PakR7sGd\") { TDTime = \"0:46.956\"; TDGoal = 46956; }\nif(Map.MapInfo.MapUid == \"3Nmo8NclUVIpuArHee1OJXd7q20\") { TDTime = \"2:01.901\"; TDGoal = 121901; }\nif(Map.MapInfo.MapUid == \"krRxqqA4Eh1iwKShrn5vRJ0M8H9\") { TDTime = \"0:43.024\"; TDGoal = 43024; }\nif(Map.MapInfo.MapUid == \"pi0FmvZmr4FT0EkL6fE34ZRZPVm\") { TDTime = \"0:47.192\"; TDGoal = 47192; }\nif(Map.MapInfo.MapUid == \"qDpi8mz5P2eCNVOkfvisn9Z_M9c\") { TDTime = \"0:41.696\"; TDGoal = 41696; }\nif(Map.MapInfo.MapUid == \"iIWN7PexPNxhGhCKkVmk9j3pNYk\") { TDTime = \"1:09.210\"; TDGoal = 69210; }\nif(Map.MapInfo.MapUid == \"dArDGtfYQPte819UFA_35c7Jpgh\") { TDTime = \"2:52.656\"; TDGoal = 172656; }\nif(Map.MapInfo.MapUid == \"EH4nf8VXv6fAXLdhGYOQz1LM3Tk\") { TDTime = \"1:05.130\"; TDGoal = 65130; }\nif(Map.MapInfo.MapUid == \"FMieDDGOAwpXVisGRaay18HPu70\") { TDTime = \"0:49.308\"; TDGoal = 49308; }\nif(Map.MapInfo.MapUid == \"KyAXpFpXuUVDZQncN24VLniyQH0\") { TDTime = \"0:41.487\"; TDGoal = 41487; }\nif(Map.MapInfo.MapUid == \"FhcfV_F66ez3v9zTIPJtZz_Qxte\") { TDTime = \"1:09.908\"; TDGoal = 69908; }\nif(Map.MapInfo.MapUid == \"fDUySVC83qgtyKd3tAKbyrUTCyf\") { TDTime = \"3:23.013\"; TDGoal = 203013; }\nif(Map.MapInfo.MapUid == \"eho1V0npoKPbLZMeqhT20WEXcx0\") { TDTime = \"1:10.504\"; TDGoal = 70504; }\nif(Map.MapInfo.MapUid == \"FIweya9BFNlLe4QayGvDZZeOJhj\") { TDTime = \"0:55.993\"; TDGoal = 55993; }\nif(Map.MapInfo.MapUid == \"0nJCC65KDq8wEnu9r488Z4KdZXd\") { TDTime = \"0:54.428\"; TDGoal = 54428; }\nif(Map.MapInfo.MapUid == \"MJHMdiyUVC68MNPVV5hwWE6CQX\") { TDTime = \"1:37.178\"; TDGoal = 97178; }\nif(Map.MapInfo.MapUid == \"ipm7ukiOrMineS1aHIxghCfkDA7\") { TDTime = \"2:01.195\"; TDGoal = 121195; }\nif(Map.MapInfo.MapUid == \"LyfHT_vqdDTeYPHlVeqcK0orbj1\") { TDTime = \"1:08.698\"; TDGoal = 68698; }\nif(Map.MapInfo.MapUid == \"bmJW8IhHoQiYAwoQW81chlQAr09\") { TDTime = \"0:57.940\"; TDGoal = 57940; }\nif(Map.MapInfo.MapUid == \"LsdRidAAMcDiipSpjRw1GuSRkr7\") { TDTime = \"1:31.104\"; TDGoal = 91104; }\nif(Map.MapInfo.MapUid == \"dCDzG1quVV66HoXU5kgsWNeML0l\") { TDTime = \"0:51.804\"; TDGoal = 51804; }\nif(Map.MapInfo.MapUid == \"F2X_qJtLTsr_Ybk7hSk7Vpt2_p9\") { TDTime = \"3:18.681\"; TDGoal = 198681; }\nif(Map.MapInfo.MapUid == \"Cj4TJm7Je2zJFxce3VArh35c35f\") { TDTime = \"1:33.753\"; TDGoal = 93753; }\nif(Map.MapInfo.MapUid == \"f_6_mQuDIqNeJLAlnIAlC9c45Og\") { TDTime = \"0:57.396\"; TDGoal = 57396; }\nif(Map.MapInfo.MapUid == \"uksTK9yxnXdE7aKnwKhJeoxYK7l\") { TDTime = \"1:25.248\"; TDGoal = 85248; }\nif(Map.MapInfo.MapUid == \"1SGJVgDg63R4pE3XWKrUsbc96Cb\") { TDTime = \"1:50.975\"; TDGoal = 110975; }\nif(Map.MapInfo.MapUid == \"Gdpm02uXTvSLhzbA2yAF3MGyrR7\") { TDTime = \"1:45.608\"; TDGoal = 105608; }\nif(Map.MapInfo.MapUid == \"tdSLUTsyERwEz5_kF89jZob1dnb\") { TDTime = \"1:04.440\"; TDGoal = 64440; }\nif(Map.MapInfo.MapUid == \"PwqKtpp9AeWdklb2e6n1FHi_Qyf\") { TDTime = \"0:55.444\"; TDGoal = 55444; }\nif(Map.MapInfo.MapUid == \"o_yd_otJJyiMXYJ1FTWCbPpVOPm\") { TDTime = \"0:45.348\"; TDGoal = 45348; }\nif(Map.MapInfo.MapUid == \"dZrC7tbSLf_gd9SLuVZlZoHYyKi\") { TDTime = \"1:11.743\"; TDGoal = 71743; }\nif(Map.MapInfo.MapUid == \"ub8B4iFEg6u7bXEuXOJQKxkcaVa\") { TDTime = \"3:50.435\"; TDGoal = 230435; }\nif(Map.MapInfo.MapUid == \"BBJ3GDjzvFRWOaD6lDSN1OfGnv\") { TDTime = \"1:29.358\"; TDGoal = 89358; }\nif(Map.MapInfo.MapUid == \"fDgNq0jTJJe_9uOwa3INVr1zGR9\") { TDTime = \"0:55.472\"; TDGoal = 55472; }\nif(Map.MapInfo.MapUid == \"VFiGxwPZT__VymNhHvzC7lSKsDc\") { TDTime = \"1:45.350\"; TDGoal = 105350; }\nif(Map.MapInfo.MapUid == \"CyzK3bS5J6lCY_RvQMORI4DPYvm\") { TDTime = \"1:05.156\"; TDGoal = 65156; }\nif(Map.MapInfo.MapUid == \"Ouw0TlRpJ7VSBmK1FgQowyVTAab\") { TDTime = \"1:39.291\"; TDGoal = 99291; }\nif(Map.MapInfo.MapUid == \"yl0KhVnZE_mrmnFzGaIX4XLpw42\") { TDTime = \"1:04.588\"; TDGoal = 64588; }\nif(Map.MapInfo.MapUid == \"zCi98ja74OipnR5GwwLokbV_nf1\") { TDTime = \"0:54.842\"; TDGoal = 54842; }\nif(Map.MapInfo.MapUid == \"UpYkn8JFC5kioxDgK9clHp_hERd\") { TDTime = \"0:49.046\"; TDGoal = 49046; }\nif(Map.MapInfo.MapUid == \"XCfmmnX_M_ctxfHt6anW_Ytukx5\") { TDTime = \"0:51.141\"; TDGoal = 51141; }\nif(Map.MapInfo.MapUid == \"C6QTj4DgTst8hekMPxMG3Sr9TF3\") { TDTime = \"3:14.061\"; TDGoal = 194061; }\nif(Map.MapInfo.MapUid == \"dTDcCij9duFSlYgAycE__0VkHu1\") { TDTime = \"1:01.857\"; TDGoal = 61857; }\nif(Map.MapInfo.MapUid == \"Iw89lemUd0HBXx2RAcOGiabSqm6\") { TDTime = \"0:58.548\"; TDGoal = 58548; }\nif(Map.MapInfo.MapUid == \"alILbsbtcdzR1bYJDDd36n26MGm\") { TDTime = \"0:43.971\"; TDGoal = 43971; }\nif(Map.MapInfo.MapUid == \"gXrH4ISiKX2nqFLn7xKdwe8u369\") { TDTime = \"0:54.698\"; TDGoal = 54698; }\nif(Map.MapInfo.MapUid == \"jV1HYr_Vp3uijy8jgaC5TkHkRs\") { TDTime = \"1:03.776\"; TDGoal = 63776; }");
        src=src.Replace("if(Solo_ChallengeAuthorIsPossible)","if(True)");
        src=src.Replace("{{{TMC_MEDAL_AUTHOR}}},","{{{TMC_MEDAL_PLAYER}}}, {{{TMC_MEDAL_PLAYER}}},");
        src=src.Replace("\"{{{Medals::GetCompletMedalName(TMC_MEDAL_AUTHOR)}}}\",","\"STM\", \"RTM  /  AUTHOR\",");
        src=src.Replace(" TimeAuthor,"," \"{{{TDTime}}}\", TimeAuthor,");
        src=src.Replace("\"\"\"  \"{{{MedalIcon}}}\",","\"\"\"  \"{{{MedalIcon}}}\", \"{{{MedalIcon}}}\",");
        src=src.Replace("1 => {{{Colors::GetColor(\"GreenMaster\")}}},","1 => <0.,0.94,0.86>, 2 => {{{Colors::GetColor(\"GreenMaster\")}}},");
        src=src.Replace("2 => {{{Colors::GetColor(\"GoldShiny\")}}},","3 => {{{Colors::GetColor(\"GoldShiny\")}}},");
        src=src.Replace("3 => {{{Colors::GetColor(\"SilverShiny\")}}},","4 => {{{Colors::GetColor(\"SilverShiny\")}}},");
        src=src.Replace("4 => {{{Colors::GetColor(\"BronzeShiny\")}}},","5 => {{{Colors::GetColor(\"BronzeShiny\")}}},");
        src=src.Replace("5 => <0.,0.,0.>","6 => <0.,0.,0.>");
    }
    if(name.EndsWith("/UI.Script.txt")){
        src=src.Replace("\"Ingame/Medal.dds\"","\"Menus/Achievements/Medal.dds\"");
        src=src.Replace("id=\"Frame_RacePosition\" pos=\"140 80\"","id=\"Frame_RacePosition\" pos=\"134 84\" scale=\"0.86\"");
        src=src.Replace("id=\"Quad_Flag\"        halign=\"center\" valign=\"center\" z-index=\"1\" pos=\"-19.0 0\" size=\"6.0 5\" bgcolor=\"009\"","id=\"Quad_Flag\" halign=\"center\" valign=\"center\" z-index=\"1\" pos=\"-19.0 0\" size=\"6.0 5\"");
        src=src.Replace("id=\"Label_MapName\"  halign=","id=\"Label_MapName\" textprefix=\"#\" halign=");
        src=src.Replace("<quad halign=\"right\" valign=\"center\" z-index=\"0\" pos=\"1.9 -4.6\" size=\"13 18\"","<quad id=\"TDMedal\" halign=\"right\" valign=\"center\" z-index=\"0\" pos=\"1.9 -4.6\" size=\"13 18\"");
        src=src.Replace("Void UpdateWayPoint(Integer","// Populate MP4's solo frames with the selected target and the player's actual best.\nText TDClock(Integer Value) {\n    if(Value < 0) return \"-:--.---\";\n    declare Text Digits = Value ^ \"\";\n    return TL::TimeToText(Value, True) ^ TL::SubText(Digits, TL::Length(Digits)-1, 1);\n}\nVoid TDComparison(Integer Split) {\n    declare netread Integer[Integer] Net_TimesOnMap for UI;\n    declare netread Integer Net_BestTimePlayer for UI;\n    declare netread Integer[][] Net_OpponentsCheckpointsTime for UI;\n    declare Integer TDChoice for LocalUser;\n    declare Integer TDSTM for LocalUser;\n    declare Text TDUID for LocalUser;\n    declare Integer Choice = TDChoice;\n    if(TDUID != Map.MapInfo.MapUid || Choice < 0 || Choice > 5) Choice = 5;\n    declare Integer Best = Net_BestTimePlayer;\n    if(Best <= 0 && Net_TimesOnMap.existskey(4)) Best = Net_TimesOnMap[4];\n    if(Best <= 0) Best = -1;\n    declare Integer Goal = -1;\n    declare Text Caption = \"PB\";\n    declare Vec3 Tint = <1.,1.,1.>;\n    if(Choice == 0) {\n        Goal = TDSTM;\n        Caption = \"STM\";\n        Tint = <0.,0.94,0.86>;\n    } else if(Choice < 5) {\n        if(Net_TimesOnMap.existskey(Choice-1)) Goal = Net_TimesOnMap[Choice-1];\n        Caption = C_MedalsName[Choice-1];\n        if(Choice == 1) Caption = \"RTM\";\n        Tint = C_ColorMedals[Choice-1];\n    }\n    declare CMlFrame TitlePanel <=> (Page.MainFrame.GetFirstChild(\"Frame_MapTitle\") as CMlFrame);\n    declare CMlFrame Panel <=> (Page.MainFrame.GetFirstChild(\"Frame_RacePosition\") as CMlFrame);\n    declare CMlQuad Badge <=> (TitlePanel.GetFirstChild(\"TDMedal\") as CMlQuad);\n    TitlePanel.Show();\n    Badge.Visible = False;\n    if(Best > 0) {\n        for(M, 0, 3) {\n            if(Net_TimesOnMap.existskey(M) && Best <= Net_TimesOnMap[M]) {\n                Badge.Colorize = C_ColorMedals[M];\n                Badge.Visible = True;\n                break;\n            }\n        }\n        if(TDUID == Map.MapInfo.MapUid && Best <= TDSTM) {\n            Badge.Colorize = <0.,0.94,0.86>;\n            Badge.Visible = True;\n        }\n    }\n    Panel.Show();\n    declare Integer Gap = 0;\n    declare Boolean Known = Best > 0 && Goal > 0;\n    if(Known) Gap = Best - Goal;\n    declare Text GapLabel = \"PB DELTA\";\n    if(Split >= 0 && Net_OpponentsCheckpointsTime.existskey(0) && Net_OpponentsCheckpointsTime[0].existskey(Split)) {\n        declare Integer Reference = Net_OpponentsCheckpointsTime[0][Split];\n        if(Reference > 0) {\n            Known = True;\n            Gap = GameTime - GUIPlayer.RaceStartTime - Reference;\n            GapLabel = \"CP\";\n            if(Choice <= 1 || Choice == 5) GapLabel = \"CP / PB\";\n        }\n    }\n    for(K, 0, 2) {\n        declare CMlFrame Row <=> (Panel.GetFirstChild(\"Frame_Player\"^K) as CMlFrame);\n        declare CMlLabel Who <=> (Row.GetFirstChild(\"Label_PlayerName\") as CMlLabel);\n        declare CMlLabel Score <=> (Row.GetFirstChild(\"Label_PlayerTime\") as CMlLabel);\n        declare CMlQuad Icon <=> (Row.GetFirstChild(\"Quad_Flag\") as CMlQuad);\n        declare CMlQuad Background <=> (Row.GetFirstChild(\"Quad_BgColor\") as CMlQuad);\n        LibManialink_AnimStop(Row);\n        Row.RelativePosition_V3.X = -10.;\n        Row.RelativePosition_V3.Y = 1.8 - 7.8*K;\n        Row.Visible = K == 0 || (K == 1 && Goal > 0) || (K == 2 && Known);\n        Background.Opacity = 0.;\n        Score.TextColor = <1.,1.,1.>;\n        Icon.Visible = K == 0 || K == 1;\n        if(K == 0) {\n            Who.Value = \"PB\";\n            Score.Value = TDClock(Best);\n        } else if(K == 1) {\n            Who.Value = Caption;\n            Score.Value = TDClock(Goal);\n            Icon.ChangeImageUrl(\"{{{IMGPATH^IMG_MiniMedal}}}\");\n            Icon.Colorize = Tint;\n        } else {\n            Who.Value = GapLabel;\n            if(Gap < 0) {\n                Score.Value = \"-\" ^ TDClock(-Gap);\n                Score.TextColor = <0.45,0.8,1.>;\n            } else {\n                Score.Value = \"+\" ^ TDClock(Gap);\n                if(Gap > 0) Score.TextColor = <1.,0.38,0.38>;\n            }\n        }\n    }\n}\n\nVoid UpdateWayPoint(Integer");
        src=src.Replace("G_PrevCurrentNbLaps = 0;","TDComparison(-1); G_PrevCurrentNbLaps = 0;");
        src=src.Replace("UpdateWayPoint(Event.LapTime, Event.CheckpointInLap, Event.CheckpointInRace);","UpdateWayPoint(Event.LapTime, Event.CheckpointInLap, Event.CheckpointInRace); TDComparison(Event.CheckpointInRace);");
        src=src.Replace("Frame_RacePosition.Hide();\n\t}\n\n\tFrame_Chrono.Show();","Frame_RacePosition.Show();\n\t}\n\n\tFrame_Chrono.Show();");
    }
    string dir=dst.Replace("\\","/");
    dir=dir.SubStr(0,dir.LastIndexOf("/"));
    EnsureInstallFolder(dir);
    IO::File outFile(tmp,IO::FileMode::Write);
    outFile.Write(src);
    outFile.Close();
    if(StockDigest(tmp)!=result || IO::FileExists(dst) || IO::FolderExists(dst)){
        stockFailure+=" output verification "+StockDigest(tmp);
        IO::Delete(tmp);return false;
    }
    IO::Move(tmp,dst);
    TrackStock(dst);
    return StockDigest(dst)==result;
}
bool cachingArt=false;
void CacheStockArt(){
    cachingArt=true;
    try { CheckStockArt(); }
    catch { print("MP4 texture cache: "+getExceptionInfo()); }
    cachingArt=false;
}
bool StageStockArt(){
    if(!useLagoon || lagoonReady)return true;
    if(stagingRoot=="")return false;
    return CheckStockArt();
}
bool StockArt(const string &in name,const string &in expected){
    auto app=cast<CGameManiaPlanet>(GetApp());
    stockFailure=name;
    if(app is null || app.CurrentPlayground !is null || app.EditorBase !is null || app.Operation_InProgress)return false;
    string dst=IO::FromAppFolder("GameData/Media/TNSLagoon03/"+name);
    if(IO::FileExists(dst))return StockDigest(dst)==expected;
    string tmp=dst+".tns-part";
    if(IO::FolderExists(dst)||IO::FileExists(tmp)||IO::FolderExists(tmp))return false;
    string key="Media/MEDIABROWSER_HiddenResources/Common/Images/"+name;
    string file=StockSource(key,expected);
    if(file=="")return false;
    if(cachingArt)return true;
    if(stagingRoot!=""){
        dst=stagingRoot+"Media/TNSLagoon03/"+name;
        if(IO::FileExists(dst))return StockDigest(dst)==expected;
        CheckFree(dst);
        tmp=dst+".tns-part";
    }
    string dir=dst.Replace("\\","/");
    dir=dir.SubStr(0,dir.LastIndexOf("/"));
    EnsureInstallFolder(dir);
    IO::Copy(file,tmp);
    if(StockDigest(tmp)!=expected||IO::FileExists(dst)||IO::FolderExists(dst)){
        if(IO::FileExists(tmp))IO::Delete(tmp);
        return false;
    }
    IO::Move(tmp,dst);
    if(stagingRoot=="")TrackStock(dst);
    return StockDigest(dst)==expected;
}
bool CheckStockArt() {
        if(!StockArt("Ingame/Arrow_v.dds","db1083fcab8a5b93aa59450a231f016435549af0386e910dd1f41b2bd6b3e4ec"))return false;
    yield();
    if(!StockArt("Ingame/Arrow.dds","bab8c15211729d1c418ea154630e056b185b4c8af10c9277fa8d5ef1adc648fd"))return false;
    yield();
    if(!StockArt("Ingame/Chrono.dds","7fc4db5e8360b02ddb239dba127a859c789fd918d46b4a7593b0cb7625cded21"))return false;
    yield();
    if(!StockArt("Ingame/FooterKMH.dds","5b2a709468740578bcecae9c6e18095c6da169fe3b4e242ae1aeeec57f93d6cd"))return false;
    yield();
    if(!StockArt("Ingame/FootLine_Distance.dds","9225658f343f46d348a14a0578c7f6f71a651431712a2b5f27888d72b3f1127f"))return false;
    yield();
    if(!StockArt("Ingame/FootLine_Laps.dds","567cb74430d0080fc6a54adc75f0dc12d3e045f342640c27c9f37a25fd761f0a"))return false;
    yield();
    if(!StockArt("Ingame/FootLine_RaceTime.dds","22f959919f2c3fbaa75389fea0a6723677aeea357b9fa8363c0889bce88d0017"))return false;
    yield();
    if(!StockArt("Ingame/Icon_Zone.dds","1b8f7e9158362ddfc4f29a088d75196c59aa2999e6d89546fb2f5584856096c6"))return false;
    yield();
    if(!StockArt("Ingame/Ingame_Medal.dds","d429c50ae6a1f0e8418bc3e13bc5e7fee63ffe043f8bee03a2fd87af2f4d748a"))return false;
    yield();
    if(!StockArt("Ingame/MedalButton2.dds","28ae058d96cba4653a01ef7109a64a49032edd7f12e7be7da3a518eea559ff98"))return false;
    yield();
    if(!StockArt("Ingame/MedalEmpty_Down.dds","e354b04a38794dc41cff19d5768456986b6513fd6bc8980e07a407098fc847b9"))return false;
    yield();
    if(!StockArt("Ingame/MedalEmpty_Up.dds","0af7994bfef457c1075c6e27e07dc4f92e82a0639da962c4a5fb946735db3b45"))return false;
    yield();
    if(!StockArt("Ingame/MedalEmpty.dds","74dc697fc28f297abe0a79b94f9fb0c42998e90b15c318326db807c45155d724"))return false;
    yield();
    if(!StockArt("Ingame/Modes/MultiLap.dds","c662c7f8e0c8c3a3d8572cdcf9540d9b46a9fc2f77eefaf0580c4273fc386bc1"))return false;
    yield();
    if(!StockArt("Ingame/Modes/Split_RankBG.dds","76524e5a6e464b1a56162fb0c862eb6600482814249e277e00db1dd0af124c35"))return false;
    yield();
    if(!StockArt("Ingame/NewSpeed-gauge1.dds","ebc2845a0e18366b2abcaf5059374b47d3a101bf449850faf996b1d84bf27579"))return false;
    yield();
    if(!StockArt("Ingame/NewSpeed-gauge2.dds","913737dc0d6091253712d811995eb4c4154812d4e9b5d45ae80b2293891cbca7"))return false;
    yield();
    if(!StockArt("Ingame/NewSpeed-gauge3.dds","3183fb3199dc65d10cedf1137e54aec77e9f84de90760080c3824bfe8d1607ac"))return false;
    yield();
    if(!StockArt("Ingame/QuadSelect.dds","43ef66dbc20a64c726bd94d5e78d9c6f4f66c301b148d24f2b9d4bd5fd274239"))return false;
    yield();
    if(!StockArt("Ingame/Reward_LeftBG.dds","6eb5c484ffa7b5f010ff778dcf8434a431a19d03d81ad2e5424eba340027632f"))return false;
    yield();
    if(!StockArt("Ingame/Reward_RightBG.dds","53b4e85e652ad14ab260d832817c61772f6a620025a5fced0a21ee0cb8b2d1a3"))return false;
    yield();
    if(!StockArt("Ingame/SpeedBarre.dds","4da3f0f11af8d63ce9da6d6ff3480ce4ebbca092e39abf60e963caf3ec58a884"))return false;
    yield();
    if(!StockArt("Ingame/SpeedGaugeBG2.dds","cb6342722a7f66f850aad5b90c633eb182115c09dbad3bcdceb0616750ede37a"))return false;
    yield();
    if(!StockArt("Menus/Achievements/Medal_Down.dds","79052f279847d256c22249812578467e0734bb29a1ad9a414288dfbf9995a03a"))return false;
    yield();
    if(!StockArt("Menus/Achievements/Medal_Up.dds","560a3abfe65ff9bf79f322f7df2a476569ee0ad0e3f7eb4a178a940e042b9643"))return false;
    yield();
    if(!StockArt("Menus/Achievements/Medal.dds","07e5f35dca5949fc6669788a730058aabbfa9358f500a487a70868c565cc3cf6"))return false;
    yield();
    if(!StockArt("Menus/Buttons/Button_Scroll_v.dds","d3bf11858c7417e0ebcaf3115a201b32c92b4fb52d70546ddd44b32cdc65c8b1"))return false;
    yield();
    if(!StockArt("Menus/Buttons/Checkbox_Open.dds","94f64d54dbb770c5e6a247b2644dbf8599212f4500728dc600e6531879ae8bdc"))return false;
    yield();
    if(!StockArt("Menus/Buttons/FlecheTri.dds","24361370c44f75daccade010f9e5225671bba142044cd09855fa70ebfbc32d4f"))return false;
    yield();
    if(!StockArt("Menus/Buttons/Global_Back.dds","9b85f1ba1da1270af4b01fc502422db10c8e7b2ca78f686c1bb81c23f024c4a5"))return false;
    yield();
    return true;
}
bool CheckStock() {
    if(!CheckStockArt())return false;
    if(!StockFile("Libs/Nadeo/Common/ManiascriptTools/Dump.Script.txt","Libs/TDStock11/Libs/Nadeo/Common/ManiascriptTools/Dump.Script.txt","b639e40a3ea8ddb9bd9a2d52f71e3b2ef6454a138103c1f98e294d53141cf67e","b639e40a3ea8ddb9bd9a2d52f71e3b2ef6454a138103c1f98e294d53141cf67e",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/Common/ManialinkTools/2DArrayCardBuilder.Script.txt","Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/2DArrayCardBuilder.Script.txt","e73f9bfdabc7d43e7b681430d50bea6a55796c20009d3ef97226ea5b075ea236","e73f9bfdabc7d43e7b681430d50bea6a55796c20009d3ef97226ea5b075ea236",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/MP4/TPLagoon/LibButton_Img.Script.txt","Libs/TDStock11/Libs/Nadeo/MP4/TPLagoon/LibButton_Img.Script.txt","e51b61cd78fe3f61186f7a24c14c29ec68ce7265edf3da076e1b7d02a257161a","200339b5ce477057dac6ad8dcd501e588b7b6a466a5934b59569e01b357f3bdc",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/MP4/Common/Components/ListDisplayer/LBListDisplayer.Script.txt","Libs/TDStock11/Libs/Nadeo/MP4/Common/Components/ListDisplayer/LBListDisplayer.Script.txt","0393db49741322587dcb549cf24ac67a0b0081b357859f7304c67d0c12c7b867","f8575609c73a6a562567b492de2e457cf673594730a988eb870c3508c4783fee","Libs/Nadeo/Common/ManialinkTools/2DArrayCardBuilder.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/2DArrayCardBuilder.Script.txt;Libs/Nadeo/MP4/Common/DesignManialinks.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/DesignManialinks.Script.txt;Libs/Nadeo/MP4/Common/GlobalVariables.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/GlobalVariables.Script.txt;Libs/Nadeo/Common/Core/Logger.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Core/Logger.Script.txt;Libs/Nadeo/Common/ManiascriptTools/Dump.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManiascriptTools/Dump.Script.txt;Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt;Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/Nadeo/MP4/Common/DesignManialinks.Script.txt","Libs/TDStock11/Libs/Nadeo/MP4/Common/DesignManialinks.Script.txt","ae1556dbda6b1d1beadaec57fb9ea567da50dd59c4cdc48ef7163edf3435c7b7","8e60d3e1b4941ed08587ae8b00daf068dc1d2d0b29692b99371bbe6d12170bcf","Libs/Nadeo/MP4/TPLagoon/LibButton_Img.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/TPLagoon/LibButton_Img.Script.txt;Libs/Nadeo/Common/Core/Logger.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Core/Logger.Script.txt;Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt;Libs/Nadeo/MP4/Common/GlobalVariables.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/GlobalVariables.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt","a64002f04487cb535e7f6f0385a7b6c8a5b6dfb77773289f2767144b5dfcaf8b","d650250a65f7964e2527c544b691ee0e09eb608eb6a0abae2cfa5d1b709f2253","Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt","2f853bc98addb2f71327cfc3ffdb063070ce08782daae2fbe371ea22eb1d19cd","6ad6e3f699992022c3b9abd4cca2af4a0bfff02e65d425feec5693c8dee9544c","Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt;Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/Layers/LB_PairingPad.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_PairingPad.Script.txt","1e7ded339757be6e5ceb200d1aa56bca5edb8fba75b1d5afd50a2e34a582be36","35e86ba55e0a8da9cbb1eef8a94b5740797dd84b10e2246822ff689e702f7a10","Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt;Libs/Trackmania/Ingame/Medals.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Medals.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt;Libs/Trackmania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt;Libs/Trackmania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/SplitScreenLibManialinkCoef.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/SplitScreenLibManialinkCoef.Script.txt","76ec94ba9ab19bc0dceacf46723008dbb609a3bd91e1fc4982e42e766476438c","76ec94ba9ab19bc0dceacf46723008dbb609a3bd91e1fc4982e42e766476438c",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Prompter2.Script.txt","Libs/TDStock11/Libs/TrackMania/Prompter2.Script.txt","3171892077c580a77cc2e36516ff4ef1090f2384a3b55749dc7d160cec94846c","3171892077c580a77cc2e36516ff4ef1090f2384a3b55749dc7d160cec94846c",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/HSVColors.Script.txt","Libs/TDStock11/Libs/TrackMania/HSVColors.Script.txt","db51e224b2881d3cf321bd60b455127c129b4fc2613b5098e28a1625c04d0332","db51e224b2881d3cf321bd60b455127c129b4fc2613b5098e28a1625c04d0332",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt","Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt","d4cbd2dc54b258ff5f291b1238f8323128385da4070b33aeb36aefa8c9451e7e","d4cbd2dc54b258ff5f291b1238f8323128385da4070b33aeb36aefa8c9451e7e",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/Layers/LB_WorldRecord.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_WorldRecord.Script.txt","12573f785fab12f4a007d92940a1bcfd63d188ee56cd6d35d746df7814d953fc","ab7b0e56af867bea4e138d22ec67ca3af06a9f770aca49ab3e83bc9a9507429e","Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt;Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt;Libs/Nadeo/MP4/TPLagoon/LibButton_Img.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/TPLagoon/LibButton_Img.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/Layers/LB_RecordCenter.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_RecordCenter.Script.txt","cbbab7fe9b0a3dd596bd765dfc31b8ca8eb9325f0c1027cc3ba0aa1b8264ec97","d0388f4e9cda833865be247ac35fe72fa61d6c4361c3e264392b07ce8b11c28e","Libs/Trackmania/Ingame/Medals.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Medals.Script.txt;Libs/Trackmania/Ingame/UI/UIButtonNamesPopup.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIButtonNamesPopup.Script.txt;Libs/Nadeo/MP4/Common/Components/ListDisplayer/LBListDisplayer.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Components/ListDisplayer/LBListDisplayer.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/Layers/LB_MenuAfterRace.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_MenuAfterRace.Script.txt","9825ee4bd6f96ef320cb65a006f9a3daf3c438543ddfefa93b7e0221bb067abe","6ab47074e519dbeb8936cfbde2c3b587b71e26d02a3d5f22f954dffdcdb4c0de","Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt;Libs/Trackmania/Ingame/Medals.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Medals.Script.txt;Libs/Trackmania/Ingame/UI/UIButtonNamesPopup.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIButtonNamesPopup.Script.txt;Libs/Trackmania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt;Libs/Trackmania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt;Libs/Nadeo/MP4/Common/DesignManialinks.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/DesignManialinks.Script.txt;Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/Layers/LB_MenuStart.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_MenuStart.Script.txt","ab92a680055f19516b58f099306e73bc506d3ab8b623a9923d52ae8ea2bc62e4","d7f45bf4eceeb943ec7a602657f34adbc59d0f3b1c462961f9eb963653f4c291","Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt;Libs/Trackmania/Ingame/UI/UIButtonNamesPopup.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIButtonNamesPopup.Script.txt;Libs/Trackmania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt;Libs/Trackmania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/Layers/LB_MedalSelection.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_MedalSelection.Script.txt","e1510e08b6d5c7e410ca29878a76aee111605f6f0ddc1d1a8d7bb129819cbf32","9913af18c62003867138236dba27bdc6ac65466e42aada420a8535e6f64848d4","Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt;Libs/Trackmania/Ingame/Medals.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Medals.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt;Libs/Trackmania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_SoloMapInfosBase.Script.txt;Libs/Trackmania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/Inject_QuadsSelector.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt","Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt","cbba80a4c3b957c544adb3b619a7bcdb73266f46e3957245ffdb6c45ce579766","cbba80a4c3b957c544adb3b619a7bcdb73266f46e3957245ffdb6c45ce579766",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt","Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt","692f405f18c1e951cf83268f5dd70540535bb8e498e611e5224bf4a7257494ea","692f405f18c1e951cf83268f5dd70540535bb8e498e611e5224bf4a7257494ea",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/UIButtonNamesPopup.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIButtonNamesPopup.Script.txt","997f408d035f93599d389508b73b832932e9a6fa17f72808083312fa69d3f999","997f408d035f93599d389508b73b832932e9a6fa17f72808083312fa69d3f999",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/UIRankMessage.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIRankMessage.Script.txt","435141f970c6af6c127018683a01435225078fcc288db9ccf89fdcff93b68cbd","435141f970c6af6c127018683a01435225078fcc288db9ccf89fdcff93b68cbd",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/UIPairingPads.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIPairingPads.Script.txt","424625b05776ba44752d0839d869a6a384e3cba537965d481a2c078864c1a10b","fd5a00ecc949fa96c9b6880f50d71a833899f00c2bed00209ffd0aa602e22532","Libs/Trackmania/Ingame/Game.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Game.Script.txt;Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt;Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt;Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt;Libs/Trackmania/Ingame/UI/UIButtonNamesPopup.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIButtonNamesPopup.Script.txt;Libs/Trackmania/Ingame/UI/Layers/LB_PairingPad.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_PairingPad.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/UIRewardScreens.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIRewardScreens.Script.txt","009aff6b06be83c13ff8121a49264cc7d46de3dd39f519e7fe497c8707079d02","f3fd47ce4c7f877778a52a402d4c5fdcbdee4dd1e59d4367f6c9a1e0c2126dca","Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt;Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt;Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt;Libs/Trackmania/Ingame/RewardScreens.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/RewardScreens.Script.txt;Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/UI.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/UI.Script.txt","fd86c777d5c568ed3bfa73782f5d0ce0d79ad93179c2eb49b0d07bd350cd7bac","9c0bccdd909e4619fa8c9afc7150397999fb3be83efc1f9cd942da72f88159b8","Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/Manialink3WPrevAnims.Script.txt;Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt;Libs/Trackmania/HSVColors.Script.txt|Libs/TDStock11/Libs/TrackMania/HSVColors.Script.txt;Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt;Libs/Trackmania/Ingame/Medals.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Medals.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt;Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt;Libs/Trackmania/Prompter2.Script.txt|Libs/TDStock11/Libs/TrackMania/Prompter2.Script.txt;Libs/Trackmania/Ingame/UI/SplitScreenLibManialinkCoef.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/SplitScreenLibManialinkCoef.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/Nadeo/Common/Core/Logger.Script.txt","Libs/TDStock11/Libs/Nadeo/Common/Core/Logger.Script.txt","f101824a89af9dafffa4d90f22534da8a56a0a79964e97d58cfc05990e317475","f101824a89af9dafffa4d90f22534da8a56a0a79964e97d58cfc05990e317475",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt","Libs/TDStock11/Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt","31ec376ba7f2503af07937ba6dd528287d0762826efe4f76f59ff0015f69c672","31ec376ba7f2503af07937ba6dd528287d0762826efe4f76f59ff0015f69c672",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/Common/APIs/PlayerGroups.Script.txt","Libs/TDStock11/Libs/Nadeo/Common/APIs/PlayerGroups.Script.txt","634c248329bf7a6cf6316134b0ed34f9586a01e41ae7eb4c642c0313a7a8d64b","634c248329bf7a6cf6316134b0ed34f9586a01e41ae7eb4c642c0313a7a8d64b",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/UICampaign.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/UICampaign.Script.txt","4f7f7cb87a5e0fe5b29af36dd8b5501bac490ba005fe8d92665c996a4793b13f","5f2402ab3e792a67e5d034ebac39033600adc54ed5862fc306b580715613c4ef","Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt;Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt;Libs/Trackmania/Ingame/UI/UIButtonNamesPopup.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIButtonNamesPopup.Script.txt;Libs/Trackmania/Ingame/Medals.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Medals.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt;Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt;Libs/Trackmania/Ingame/UI/Layers/LB_MedalSelection.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_MedalSelection.Script.txt;Libs/Trackmania/Ingame/UI/Layers/LB_MenuStart.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_MenuStart.Script.txt;Libs/Trackmania/Ingame/UI/Layers/LB_MenuAfterRace.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_MenuAfterRace.Script.txt;Libs/Trackmania/Ingame/UI/Layers/LB_RecordCenter.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_RecordCenter.Script.txt;Libs/Trackmania/Ingame/UI/Layers/LB_WorldRecord.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/Layers/LB_WorldRecord.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/UI/UISequences.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/UI/UISequences.Script.txt","25a82e82ef81ea6fbad28a9ad2610e48ec82758b7d2df8c9d8eebaffa5515d16","44a2af96fdb1b7a9d2dd44d61019916d7c77ede678ec5ef53f0483f6df501293","Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt;Libs/Trackmania/Ingame/Ghosts.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Ghosts.Script.txt;Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/ManialinkTools/UIPadButtons.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt;Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/ManialinkTools/FontManager.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/Game.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/Game.Script.txt","62cd785b8119dc6a364c95326626f958ef8e9c347739dd8d88625f9c8114eb1b","3db91ca50f16aa05a5719ce37e07e47bf117f40fa4c7559f731dda0961d3d7f0","Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt;Libs/Trackmania/Ingame/UI/UI.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UI.Script.txt;Libs/Trackmania/Ingame/UI/UIRewardScreens.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIRewardScreens.Script.txt;Libs/Trackmania/Ingame/UI/UIPairingPads.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIPairingPads.Script.txt;Libs/Trackmania/Ingame/UI/UIRankMessage.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIRankMessage.Script.txt;Libs/Trackmania/Ingame/UI/UIButtonNamesPopup.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UIButtonNamesPopup.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/Nadeo/Common/Components/ListDisplayer/ListDisplayerController_Ingame.Script.txt","Libs/TDStock11/Libs/Nadeo/Common/Components/ListDisplayer/ListDisplayerController_Ingame.Script.txt","62a0162cbd69b0318aa5e543e789f283f9b3ae9d2204493f1065be3d07a5b099","62a0162cbd69b0318aa5e543e789f283f9b3ae9d2204493f1065be3d07a5b099",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/MP4/Common/SharedVariables.Script.txt","Libs/TDStock11/Libs/Nadeo/MP4/Common/SharedVariables.Script.txt","d8380dab9db4e05d8f5baba3fcc43235254df3a52e5bd6c50f4a457e4d96675a","d8380dab9db4e05d8f5baba3fcc43235254df3a52e5bd6c50f4a457e4d96675a",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/MP4/Common/GlobalVariables.Script.txt","Libs/TDStock11/Libs/Nadeo/MP4/Common/GlobalVariables.Script.txt","2b7e8fa486dd114334d788648ce118ba92297a7f0fa7640392f3803a7af2024f","ef83d86569a22dfa8a7c696c6dd98708be76bcfd2416b93b38b8ef729b1f14af","Libs/Nadeo/Common/Core/Logger.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Core/Logger.Script.txt"))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/RewardScreens.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/RewardScreens.Script.txt","ea68cbc49507f88efab34340ff91212490cd9f36fc5c3aa0c55883fa4bde0797","ea68cbc49507f88efab34340ff91212490cd9f36fc5c3aa0c55883fa4bde0797",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/FlavourText.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/FlavourText.Script.txt","90f98736c756005fcc3d786fee871b23c1f7110116fa18fa627cde555c683a50","90f98736c756005fcc3d786fee871b23c1f7110116fa18fa627cde555c683a50",""))return false;
    yield();
    if(!StockFile("Libs/Nadeo/MP4/Common/Colors.Script.txt","Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt","52cf499ddabfaf7ff004173119882d294eb4ef60ee73c6cce68e449b87205855","52cf499ddabfaf7ff004173119882d294eb4ef60ee73c6cce68e449b87205855",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/Medals.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/Medals.Script.txt","11b07825afaa959100d56e3c30722b3d82dcd7158279d332d256f022e1cdb2b7","11b07825afaa959100d56e3c30722b3d82dcd7158279d332d256f022e1cdb2b7",""))return false;
    yield();
    if(!StockFile("Libs/TrackMania/Ingame/Ghosts.Script.txt","Libs/TDStock11/Libs/TrackMania/Ingame/Ghosts.Script.txt","a5582478b8271489885133ada5b2ae6b080e8a31a650683c7c4bccfd3f10602f","a5582478b8271489885133ada5b2ae6b080e8a31a650683c7c4bccfd3f10602f",""))return false;
    yield();
    if(!StockFile("Modes/TrackMania/ModeBase.Script.txt","Libs/TDStock11/Modes/TrackMania/ModeBase.Script.txt","2c340be4bc831a2ff806ff1c09f73eeae19236e92d037d6f8e8fcdfbaa45d594","7180ed3f647425b4f51916458c1ebd469f3829416c4d2c1fde356f3ae534e3af","Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Ingame/IngameLayers.Script.txt"))return false;
    yield();
    if(!StockFile("Modes/TrackMania/LocalTimeAttackBase2.Script.txt","Libs/TDStock11/Modes/TrackMania/LocalTimeAttackBase2.Script.txt","9f392dee83481faa922438e07a714f13633fb5c215837e78af5b40d059ab4db9","76d3c9be9435aaa5e3c19000ac50d749028fa2634195ccfd4c3acfe505665326","Modes/TrackMania/ModeBase.Script.txt|Libs/TDStock11/Modes/TrackMania/ModeBase.Script.txt;Libs/Trackmania/Ingame/Ghosts.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Ghosts.Script.txt;Libs/Trackmania/Ingame/Medals.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Medals.Script.txt;Libs/Nadeo/MP4/Common/Colors.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/Colors.Script.txt;Libs/Trackmania/Ingame/FlavourText.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/FlavourText.Script.txt;Libs/Trackmania/Ingame/RewardScreens.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/RewardScreens.Script.txt;Libs/Nadeo/MP4/Common/GlobalVariables.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/GlobalVariables.Script.txt;Libs/Nadeo/MP4/Common/SharedVariables.Script.txt|Libs/TDStock11/Libs/Nadeo/MP4/Common/SharedVariables.Script.txt;Libs/Nadeo/Common/Components/ListDisplayer/ListDisplayerController_Ingame.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/Components/ListDisplayer/ListDisplayerController_Ingame.Script.txt;Libs/Trackmania/Ingame/Game.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/Game.Script.txt;Libs/Trackmania/Ingame/UI/UISequences.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UISequences.Script.txt;Libs/Trackmania/Ingame/UI/UICampaign.Script.txt|Libs/TDStock11/Libs/TrackMania/Ingame/UI/UICampaign.Script.txt;Libs/Nadeo/Common/APIs/PlayerGroups.Script.txt|Libs/TDStock11/Libs/Nadeo/Common/APIs/PlayerGroups.Script.txt"))return false;
    yield();
    if(!StockFile("Modes/TrackMania/SingleMap.Script.txt","Modes/TrackMania/TDStock11.Script.txt","8f1e2a11203eb3535313e1f264435c3b1ce21ac10ef654fc7b3b25971a7b5efd","629c47e0a73be7a759aeecddeabc9944d84ff4fecfc153f3c052bfa1c2496830","Modes/TrackMania/LocalTimeAttackBase2.Script.txt|Libs/TDStock11/Modes/TrackMania/LocalTimeAttackBase2.Script.txt"))return false;
    yield();
    // MP4 caches this directory separately from Scripts. Only refresh the
    // parent listing and our own subtree, never all of UserData.
    auto media=Fids::GetGameFolder("GameData/Media/");
    if(media !is null){
        Fids::UpdateTree(media,false);
        auto added=Fids::GetGameFolder("GameData/Media/TNSLagoon03/");
        if(added !is null) Fids::UpdateTree(added,true);
    }
    if(Fids::GetGame("GameData/Media/TNSLagoon03/Ingame/SpeedGaugeBG2.dds") is null)
        print("MP4 media index pending. Use the next normal game start.");
    stockFailure="";
    return true;
}
void PrepareStock(){
    lagoonTried=true;
    try {lagoonReady=CheckStock();}
    catch {stockFailure+=" "+getExceptionInfo();}
    print(lagoonReady?"MP4 Single Map scripts verified.":"MP4 Single Map unavailable at "+stockFailure);
}

#endif

#if MP4
// Only local Single Map launches from the original Turbo gallery. Never touch
// trigger solids, steering, online modes or the definitions on disk.
[Setting name="Use measured local checkpoint respawns, including 044 (experimental)"]
bool useTurboHeight=true;
class GateLease {
    uint expected=0;
    CGameCtnBlockInfoVariant@ variant;
    string name;
    bool air;
    uint units;
    string trigger;
    vec3 stock;
    vec3 raised;
}
array<GateLease@> gateLeases;
string gateMap="";
uint gateSince=0,gateExpected=0;
bool gateEntered=false;
bool AtHeight(const vec3 &in a,const vec3 &in b){
    return Math::Abs(a.x-b.x)<0.0001f && Math::Abs(a.y-b.y)<0.0001f && Math::Abs(a.z-b.z)<0.0001f;
}
void ResetGates(){
    RestoreSlope044();
    uint restored=0,written=0;
    for(uint i=0;i<gateLeases.Length;i++){
        auto g=gateLeases[i];
        try{
            if(g.variant is null)continue;
            written++;
            if(AtHeight(g.variant.SpawnTrans,g.raised)){
                g.variant.SpawnTrans=g.stock;
                if(AtHeight(g.variant.SpawnTrans,g.stock))restored++;
            }
        }catch{print("Gate reset failed "+g.name+" "+getExceptionInfo());}
    }
    if(written>0)print("Turbo height reset "+restored+"/"+written);
    gateLeases.Resize(0);gateEntered=false;gateMap="";gateExpected=0;
}
void RaiseGate(uint expected,const string &in name,bool air,uint units,const string &in trigger,const vec3 &in stock,const vec3 &in raised){
    GateLease@ g=GateLease();
    g.name=name;g.air=air;g.units=units;g.trigger=trigger;
    g.stock=stock;g.raised=raised;g.expected=expected;gateExpected+=expected;
    gateLeases.InsertLast(g);
}
bool GateTriggerName(const string &in actual,const string &in expected){
    if(actual==expected)return true;
    if(!actual.StartsWith(expected+"?") || actual.Length<=expected.Length+1)return false;
    for(int i=expected.Length+1;i<actual.Length;i++)if(actual[i]<48||actual[i]>57)return false;
    return true;
}
bool BindGate(CGameCtnChallenge@ map,GateLease@ g){
    uint found=0;
    CGameCtnBlockInfoVariant@ chosen;
    for(uint i=0;i<map.Blocks.Length;i++){
        auto block=map.Blocks[i];
        if(block is null || block.IsGround==g.air || block.BlockInfo is null)continue;
        auto b=block.BlockInfo;
        if(uint(b.EdWaypointType)!=2 || string(b.IdName)!=g.name)continue;
        if(block.BlockInfoVariantIndex!=0 || b.EdNoRespawn)return false;
        CGameCtnBlockInfoVariant@ v;
        if(g.air)@v=b.VariantBaseAir;else @v=b.VariantBaseGround;
        if(v is null || v.BlockUnitInfos.Length!=g.units || v.SpawnYaw!=0 || v.SpawnPitch!=0 ||
           v.WaypointTriggerSolid is null || !AtHeight(v.SpawnTrans,g.stock))return false;
        auto t=GetFidFromNod(v.WaypointTriggerSolid);
        if(t is null || !GateTriggerName(string(t.FileName),g.trigger) || (chosen !is null && chosen !is v))return false;
        @chosen=v;found++;
    }
    if(found!=g.expected || chosen is null)return false;
    @g.variant=chosen;g.stock=chosen.SpawnTrans;
    return true;
}
void SelectGates(const string &in uid){
    if(uid=="UPo3szSC7VUHvBQMPcaLA8P0nMl"){
        RaiseGate(2,"ArenaTunnelCheckpoint",true,1,"TriggerAir.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        RaiseGate(1,"ArenaTunnelCheckpoint",false,1,"TriggerGround.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        RaiseGate(1,"ArenaTunnelStraightOpen2SidesCheckpoint",false,1,"Open2SidesCheckpointTrigger.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="AcMRh6x4gYXUXaIb9CDnnER6tVg"){
        RaiseGate(1,"ArenaTunnelCheckpoint",true,1,"TriggerAir.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="NpN_t0M_LwwXu8vDpXDO1QlPmC8"){
        RaiseGate(1,"ArenaTunnelCheckpoint",true,1,"TriggerAir.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="9ikInR9LycTjz5zc7XcI19RzhTj"){
        RaiseGate(1,"ArenaTunnelCheckpoint",true,1,"TriggerAir.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        RaiseGate(2,"ArenaTunnelCheckpoint",false,1,"TriggerGround.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="tKBMYOyD3Rapb8RDlJYdpx8APn4"){
        RaiseGate(4,"ArenaTunnelCheckpoint",true,1,"TriggerAir.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="KyAXpFpXuUVDZQncN24VLniyQH0"){
        RaiseGate(1,"ArenaTunnelCheckpoint",true,1,"TriggerAir.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="eho1V0npoKPbLZMeqhT20WEXcx0"){
        RaiseGate(5,"ArenaTunnelCheckpoint",true,1,"TriggerAir.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        RaiseGate(2,"ArenaTunnelCheckpoint",false,1,"TriggerGround.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="ktePhBgAaIRi5zle_D1tH9bF3el"){
        RaiseGate(2,"StadiumPlatformCheckpointLeft",true,4,"LeftTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        RaiseGate(1,"StadiumPlatformCheckpointRight",true,4,"RightTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="dKbIOFSXb9lUAPP0CnadyOzvBN8"){
        RaiseGate(3,"StadiumPlatformCheckpointLeft",true,4,"LeftTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="vRgJ2dDyan8TWsZ_S9hSj6Ec43k"){
        RaiseGate(2,"StadiumPlatformCheckpointLeft",true,4,"LeftTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        RaiseGate(2,"StadiumPlatformCheckpointDown",true,4,"DownTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        RaiseGate(1,"StadiumPlatformCheckpointUp",true,4,"UpTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="CA3gAh1GsPIiiYjX7WpkSSXVdH2"){
        RaiseGate(1,"StadiumPlatformCheckpointLeft",true,4,"LeftTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="zCi98ja74OipnR5GwwLokbV_nf1"){
        RaiseGate(2,"StadiumPlatformCheckpointLeft",true,4,"LeftTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        RaiseGate(1,"StadiumPlatformCheckpointRight",true,4,"RightTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        RaiseGate(2,"StadiumPlatformCheckpointDown",true,4,"DownTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="C6QTj4DgTst8hekMPxMG3Sr9TF3"){
        RaiseGate(2,"StadiumPlatformCheckpointLeft",true,4,"LeftTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="Iw89lemUd0HBXx2RAcOGiabSqm6"){
        RaiseGate(2,"StadiumPlatformCheckpointLeft",true,4,"LeftTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        RaiseGate(1,"StadiumPlatformCheckpointRight",true,4,"RightTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="AyDRoCpQz0yOpM_JstgHUgtKkx4"){
        RaiseGate(1,"StadiumPlatformCheckpointRight",true,4,"RightTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="W4iaUP7IyYxcbDOjSXYVjs9On5g"){
        RaiseGate(1,"StadiumPlatformCheckpointRight",true,4,"RightTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="xypQ7MiV05aoZYT1vL0iPCoEeWb"){
        RaiseGate(1,"StadiumPlatformCheckpointRight",true,4,"RightTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="pi0FmvZmr4FT0EkL6fE34ZRZPVm"){
        RaiseGate(2,"StadiumPlatformCheckpointRight",true,4,"RightTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        RaiseGate(4,"StadiumPlatformCheckpointDown",true,4,"DownTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="dArDGtfYQPte819UFA_35c7Jpgh"){
        RaiseGate(1,"StadiumPlatformCheckpointRight",true,4,"RightTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        RaiseGate(1,"StadiumPlatformCheckpointDown",true,4,"DownTrigger.Solid.Gbx",vec3(16,16.7,16),vec3(16,18,16));
        return;
    }
    if(uid=="XUuBzeBgKAx0m6MMstYeTuWZGdb"){
        RaiseGate(1,"ArenaTunnelCheckpoint",false,1,"TriggerGround.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        RaiseGate(1,"ArenaTunnelStraightOpen2SidesCheckpoint",true,1,"Open2SidesCheckpointTrigger.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="KmIiEIrVpxz7vTwQH7HYiXzpd0e"){
        RaiseGate(1,"ArenaTunnelCheckpoint",false,1,"TriggerGround.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="9iktGoDZvhqgc_iYLcr9Kkx8E26"){
        RaiseGate(1,"ArenaTunnelCheckpoint",false,1,"TriggerGround.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="2HfsNUIdzA2guwQNaB7iSLrfl4n"){
        RaiseGate(1,"ArenaTunnelStraightOpen2SidesCheckpoint",true,1,"Open2SidesCheckpointTrigger.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="Xs9DrZBjJRBJxB0u3A6r2oBZFI2"){
        RaiseGate(1,"ArenaTunnelStraightOpen2SidesCheckpoint",true,1,"Open2SidesCheckpointTrigger.Solid.Gbx",vec3(32,5,32),vec3(32,6.2,32));
        return;
    }
    if(uid=="xLiIcdqfeDD0uFdt3GeggXEOkuj"){
        RaiseGate(1,"RoadRaceSlopeCheckpointDownMirror",true,2,"SlopeMirror_Trigger.Solid.Gbx",vec3(25,12.5,25.4),vec3(22.5,13.5,22));
        return;
    }
}
void BeginGates(const string &in uid){
    ResetGates();
    if(BeginSlope044(uid))return;
    if(!useTurboHeight)return;
    try{SelectGates(uid);}
    catch{print("Turbo height check skipped "+getExceptionInfo());ResetGates();return;}
    if(gateLeases.Length>0){
        gateMap=uid;gateSince=Time::Now;
        print("Turbo height prepared "+gateLeases.Length+" variants");
    }
}
void GateTick(CGameManiaPlanet@ app){
    TickSlope044(app);
    if(gateLeases.Length==0)return;
    if(!useTurboHeight||app is null||!InTurbo(app)||app.EditorBase !is null){ResetGates();return;}
    if(app.CurrentPlayground is null || app.RootMap is null || app.RootMap.MapInfo is null){
        if(gateEntered || Time::Now-gateSince>60000 || (!app.Operation_InProgress && Time::Now-gateSince>2500))ResetGates();
        return;
    }
    if(app.RootMap.MapInfo.MapUid!=gateMap){ResetGates();return;}
    if(gateEntered)return;
    if(Time::Now-gateSince>60000){ResetGates();return;}
    if(app.Operation_InProgress || app.RootMap.Blocks.Length==0)return;
    auto ui=cast<CTrackManiaRaceInterface>(app.CurrentPlayground.Interface);
    if(ui is null)return;
    auto api=cast<CTmRaceInterfaceManialinkScripHandler>(ui.ManialinkScriptHandler);
    if(api is null || api.Playground is null || api.Playground.IsLoadingScreen || ui.UiPlayer0 is null)return;
    for(uint j=0;j<gateLeases.Length;j++){
        if(!BindGate(app.RootMap,gateLeases[j])){
            print("Turbo height check skipped "+gateLeases[j].name);
            ResetGates();return;
        }
    }
    gateEntered=true;
    uint hits=0;
    for(uint j=0;j<gateLeases.Length;j++){
        auto g=gateLeases[j];
        g.variant.SpawnTrans=g.raised;
        if(AtHeight(g.variant.SpawnTrans,g.raised))hits+=g.expected;
    }
    print("Turbo height verification "+hits+"/"+gateExpected+" map blocks via live definitions");
    if(hits!=gateExpected)ResetGates();
}
#endif

#if MP4
// The normal MP4 Canyon definition has reversed road clips for this one slope.
// Keep both definitions alive and lend the complete air variant only during
// a local gallery launch of the original map. Do not shadow stock files.
[Setting name="Use the original Turbo downhill checkpoint on 044 (experimental)"]
bool useOriginalSlope044=true;
const string slopeUid044="xLiIcdqfeDD0uFdt3GeggXEOkuj";
const string slopeId044="RoadRaceSlopeCheckpointDownMirror";
CGameCtnBlockInfo@ slopeHost044;
CGameCtnBlockInfo@ slopeDonor044;
CGameCtnBlockInfoVariantAir@ slopeOriginal044;
CGameCtnBlockInfoVariantAir@ slopeActive044;
bool slopeEntered044=false;
uint slopeTime044=0;

CGameCtnBlockInfo@ LoadSlope044(const string &in folder){
    string path="GameData/"+folder+slopeId044+".EDClassic.Gbx";
    auto f=Fids::GetGame(path);
    if(f is null)return null;
    string actual=Fids::GetFullPath(f).Replace("\\","/");
    if(!GateTriggerName(actual.ToLower(),path.ToLower()))return null;
    auto b=cast<CGameCtnBlockInfo>(f.Nod);
    if(b is null)@b=cast<CGameCtnBlockInfo>(Fids::Preload(f));
    if(b is null || string(b.IdName)!=slopeId044 || uint(b.EdWaypointType)!=2 ||
       b.EdNoRespawn || b.AdditionalVariantsAir.Length!=0)return null;
    return b;
}
bool SlopeLayout044(CGameCtnBlockInfoVariantAir@ v,bool turbo){
    if(v is null || v.BlockUnitInfos.Length!=2 || v.Mobils00.Length!=1 ||
       v.SpawnYaw!=0 || v.SpawnPitch!=0 || v.WaypointTriggerSolid is null)return false;
    auto mobil=cast<CGameCtnBlockInfoMobil>(v.Mobils00[0]);
    if(mobil is null || mobil.SolidFid is null ||
       !AtHeight(mobil.GeomTranslation,vec3(0,0,0)) || !AtHeight(mobil.GeomRotation,vec3(0,0,0)))return false;
    auto tag=GetFidFromNod(v.WaypointTriggerSolid);
    if(tag is null || !GateTriggerName(string(tag.FileName),turbo?"TriggerMirror.Solid.Gbx":"SlopeMirror_Trigger.Solid.Gbx"))return false;
    if(!AtHeight(v.SpawnTrans,turbo?vec3(41.5,13.5,22):vec3(25,12.5,25.4)))return false;
    for(uint i=0;i<2;i++){
        auto u=v.BlockUnitInfos[i];
        if(u is null || u.OffsetE.x!=0 || u.OffsetE.y!=i || u.OffsetE.z!=0 ||
           u.Underground || u.ClipsE.Length!=4 || uint(u.PlacePylons)!=(i==0?3:48) ||
           uint(u.AcceptPylons)!=((!turbo && i==0)?255:12))return false;
        for(uint k=0;k<4;k++){
            auto clip=u.ClipsE[k];
            if(k!=2*i){if(clip !is null)return false;continue;}
            string want=((i==0)==turbo)?"RoadRaceClipRight":"RoadRaceClipLeft";
            if(clip is null || string(clip.IdName)!=want)return false;
        }
    }
    return true;
}
void RestoreSlope044(){
    if(slopeHost044 is null)return;
    try{
        if(slopeActive044 !is null && slopeOriginal044 !is null && slopeHost044.VariantBaseAir is slopeActive044){
            @slopeHost044.VariantBaseAir=slopeOriginal044;
            if(slopeHost044.VariantBaseAir !is slopeOriginal044){
                print("044 stock variant restoration failed");return;
            }
            print("044 stock variant restored");
        }
    }catch{print("044 restoration failed "+getExceptionInfo());return;}
    @slopeHost044=null;
    @slopeOriginal044=null;
    @slopeActive044=null;
    @slopeDonor044=null;
    slopeEntered044=false;
}
bool BeginSlope044(const string &in uid){
    if(uid!=slopeUid044 || !useOriginalSlope044 || slopeHost044 !is null)return false;
    try{
        auto app=cast<CGameManiaPlanet>(GetApp());
        if(!Ready(app) || !InTurbo(app) || app.CurrentPlayground !is null || app.EditorBase !is null)return false;
        string root=Folder(IO::FromAppFolder(""));
        if(root=="")return false;
        for(uint i=1273;i<1275;i++){
            Entry@ r=entries[i];
            if(!Same(root+"GameData/"+r.path,r)){print("044 run setup for "+r.path);return false;}
        }
        auto host=raceCopies[3];
        auto donor=LoadSlope044("CanyonCE/Media/TNS044/");
        if(host is null || donor is null || donor is host){print("044 slope definitions unavailable");return false;}
        if(!SlopeLayout044(host.VariantBaseAir,false)){print("044 unexpected MP4 road layout");return false;}
        if(!SlopeLayout044(donor.VariantBaseAir,true)){print("044 unexpected Turbo road layout");return false;}
        @slopeDonor044=donor;
        @slopeOriginal044=host.VariantBaseAir;
        @slopeActive044=donor.VariantBaseAir;
        @slopeHost044=host;
        slopeTime044=Time::Now;
        @host.VariantBaseAir=slopeActive044;
        if(host.VariantBaseAir is slopeActive044){
            print("044 original two-cell downhill variant selected before launch");
            return true;
        }
    }catch{print("044 slope unavailable "+getExceptionInfo());}
    RestoreSlope044();
    return false;
}
void TickSlope044(CGameManiaPlanet@ app){
    if(slopeHost044 is null)return;
    if(app is null || !InTurbo(app) || app.EditorBase !is null){RestoreSlope044();return;}
    if(app.CurrentPlayground is null || app.RootMap is null || app.RootMap.MapInfo is null){
        if(slopeEntered044 || Time::Now-slopeTime044>60000 ||
           (!app.Operation_InProgress && Time::Now-slopeTime044>2500))RestoreSlope044();
        return;
    }
    if(app.RootMap.MapInfo.MapUid!=slopeUid044){RestoreSlope044();return;}
    if(slopeEntered044)return;
    if(Time::Now-slopeTime044>60000){RestoreSlope044();return;}
    if(app.Operation_InProgress || app.RootMap.Blocks.Length==0 || app.CurrentPlayground.Interface is null)return;
    uint hits=0;
    for(uint j=0;j<app.RootMap.Blocks.Length;j++){
        auto item=app.RootMap.Blocks[j];
        if(item is null || item.BlockInfo is null || string(item.BlockInfo.IdName)!=slopeId044)continue;
        if(item.IsGround || item.BlockInfoVariantIndex!=0 || uint(item.BlockDir)!=0 ||
           item.BlockInfo.VariantBaseAir !is slopeActive044 || !SlopeLayout044(item.BlockInfo.VariantBaseAir,true)){
            print("044 loaded a different air variant");RestoreSlope044();return;
        }
        hits++;
    }
    if(hits!=1){print("044 unexpected slope count "+hits);RestoreSlope044();return;}
    slopeEntered044=true;
    print("044 live original variant verified 1/1, lower right and upper left clips");
}
#endif

#if MP4
// Race-specific nodes have numeric suffixes. Keep only the observed seven
// objects while the title is open. Never derive an identifier from a suffix.
array<CGameCtnBlockInfo@> raceCopies(7);
string scannedUid="", warmUid="", warmFile="", retryUid="";
uint warmAt=0, warmGroup=0;
bool warmReturning=false;
int CopySlot(const string &in id){
    if(id=="RoadThemeParkLoopOutStart")return 0;
    if(id=="RoadThemeParkLoopOutEnd")return 1;
    if(id=="RoadThemeParkFlip-FreeWheeling")return 2;
    if(id==slopeId044)return 3;
    for(uint k=0;k<3;k++)if(id==RoadId(k))return int(k)+4;
    return -1;
}
void CancelWarm(){
    warmUid="";warmFile="";warmReturning=false;
}
void ObserveCopies(CGameManiaPlanet@ app){
    if(app is null || !InTurbo(app) || app.EditorBase !is null){
        CancelWarm();retryUid="";scannedUid="";
        for(uint i=0;i<raceCopies.Length;i++)@raceCopies[i]=null;
        return;
    }
    if(warmUid!="" && Time::Now-warmAt>60000)CancelWarm();
    if(app.CurrentPlayground is null || app.RootMap is null || app.RootMap.MapInfo is null){
        scannedUid="";
        if(warmReturning && Ready(app) && HasBoard() && board.IsVisible && !boardDirty){
            if(pending=="" && warmFile==OfficialFile(selected) && !leaving && job==0 && !restartNeeded){
                pending=warmFile;pendingUid=warmUid;pendingGroup=warmGroup;boardPlay=true;retryUid=warmUid;
                print("Reopening with measured race copies "+warmUid);
            }
            CancelWarm();
        }
        return;
    }
    auto map=app.RootMap;
    string uid=map.MapInfo.MapUid;
    if(warmUid!="" && uid!=warmUid)CancelWarm();
    if(uid==scannedUid || app.Operation_InProgress || app.CurrentPlayground.Interface is null || map.Blocks.Length==0)return;
    scannedUid=uid;RoadMapChanged(uid);
    uint matched=0;
    for(uint i=0;i<map.Blocks.Length;i++){
        auto b=map.Blocks[i];
        if(b is null || b.BlockInfo is null || b.BlockInfoVariantIndex!=0)continue;
        string id=string(b.BlockInfo.IdName);
        int k=CopySlot(id);if(k<0 || (b.IsGround && k!=4))continue;
        auto fid=GetFidFromNod(b.BlockInfo);if(fid is null)continue;
        string prefix=k==3?"GameData/Canyon/":"GameData/Lagoon/";
        string want=prefix+"GameCtnBlockInfo/GameCtnBlockInfoClassic/"+id+".EDClassic.Gbx";
        string actual=Fids::GetFullPath(fid).Replace("\\","/");
        if(k>=4)want=RoadStock(uint(k-4));
        if(!GateTriggerName(actual,want) || (k<4 && actual==want))continue;
        @raceCopies[k]=b.BlockInfo;
        print("Race copy "+id+" cells="+b.BlockUnitsE.Length+" expected="+b.BlockInfo.VariantBaseAir.BlockUnitInfos.Length);
        matched++;
    }
    if(warmUid!="" && !warmReturning && matched>0 && uid==warmUid){
        warmReturning=true;print("First load registered "+matched+" placements for "+uid);
        app.BackToMainMenu();
    }
}
void PlanCopies(const string &in uid,const string &in file,uint group){
    bool repeat=uid==retryUid;retryUid="";CancelWarm();
    bool cold=RoadCold(uid);
        if(useTurboMagnets && uid=="PwqKtpp9AeWdklb2e6n1FHi_Qyf" && raceCopies[0] is null)cold=true;
    if(useTurboMagnets && uid=="VFiGxwPZT__VymNhHvzC7lSKsDc" && raceCopies[0] is null)cold=true;
    if(useTurboMagnets && uid=="Ouw0TlRpJ7VSBmK1FgQowyVTAab" && raceCopies[0] is null)cold=true;
    if(useTurboMagnets && uid=="s5Uu8nrmePxGLkrVkU8TL8uTI63" && raceCopies[1] is null)cold=true;
    if(useTurboMagnets && uid=="UqclUkIC1ITaOyKj4JdwBEJod1d" && raceCopies[1] is null)cold=true;
    if(useTurboMagnets && uid=="ub8B4iFEg6u7bXEuXOJQKxkcaVa" && raceCopies[1] is null)cold=true;
    if(useTurboMagnets && uid=="Ouw0TlRpJ7VSBmK1FgQowyVTAab" && raceCopies[1] is null)cold=true;
    if(useTurboMagnets && uid=="lKGP2Ww2uZpI_xBZH5gyHYYgzX8" && raceCopies[2] is null)cold=true;
    if(useTurboMagnets && uid=="PwqKtpp9AeWdklb2e6n1FHi_Qyf" && raceCopies[2] is null)cold=true;
    if(useOriginalSlope044 && uid==slopeUid044 && raceCopies[3] is null)cold=true;
    if(!cold || repeat)return;
    warmUid=uid;warmFile=file;warmGroup=group;warmAt=Time::Now;
    print("First load resolving race geometry "+uid);
}
#endif

#if MP4
[Setting name="Restore measured Turbo coaster exits and inverted freewheel"]
bool useTurboMagnets=true;
class MagnetLease {
    string id;
    uint expected, hits;
    CGameCtnBlockInfo@ host;
    CGameCtnBlockInfo@ donor;
    CGameCtnBlockInfoVariantAir@ before;
    CGameCtnBlockInfoVariantAir@ after;
}
array<MagnetLease@> magnets;
uint magnetSince=0;
string magnetUid="";
bool magnetEntered=false;
void RestoreMagnets(){
    for(int i=int(magnets.Length)-1;i>=0;i--){
        MagnetLease@ m=magnets[i];
        try{
            if(m.host.VariantBaseAir is m.after)@m.host.VariantBaseAir=m.before;
            if(m.host.VariantBaseAir is m.after){print("Coaster restoration pending "+m.id);continue;}
            magnets.RemoveAt(i);
        }catch{print("Coaster restoration exception "+m.id);}
    }
    if(magnets.Length==0){
        if(magnetUid!="")print("Coaster variants released "+magnetUid);
        magnetUid="";magnetEntered=false;
    }
}
CGameCtnBlockInfo@ MagnetFile(const string &in key,const string &in id){
    string p="GameData/"+key;
    auto f=Fids::GetGame(p);
    if(f is null || Fids::GetFullPath(f).Replace("\\","/").ToLower()!=p.ToLower())return null;
    auto b=cast<CGameCtnBlockInfo>(f.Nod);
    if(b is null)@b=cast<CGameCtnBlockInfo>(Fids::Preload(f));
    if(b is null || string(b.IdName)!=id || b.AdditionalVariantsAir.Length!=0)return null;
    return b;
}
bool MagnetLayout(CGameCtnBlockInfoVariantAir@ v,uint index,bool original){
    if(v is null || v.Mobils00.Length!=1)return false;
    auto model=cast<CGameCtnBlockInfoMobil>(v.Mobils00[0]);
    if(model is null || model.SolidFid is null)return false;
    bool fw=index==2, inverted=(index==0)==original;
    uint count=fw?(original?2:1):(index==0?8:(original?7:9));
    if(v.BlockUnitInfos.Length!=count)return false;
    vec3 pos=fw?vec3(32,original?16:8,0):(inverted?vec3(0,40,64):vec3(0,0,0));
    vec3 rot=fw?vec3(0,0,180):(inverted?vec3(180,0,0):vec3(0,0,0));
    if(!AtHeight(model.GeomTranslation,pos)||!AtHeight(model.GeomRotation,rot))return false;
    uint faces=0;
    for(uint i=0;i<count;i++){
        auto u=v.BlockUnitInfos[i];
        if(u is null || u.ClipsE.Length!=4)return false;
        for(uint k=0;k<4;k++){
            auto clip=u.ClipsE[k];if(clip is null)continue;
            if(u.OffsetE.x!=0 || (faces & (1<<k))!=0)return false;
            if(string(clip.IdName)!=((fw||inverted)?"RoadThemeParkFlipClip":"RoadThemeParkClip"))return false;
            if(fw){
                if(int(u.OffsetE.y)!=(original?1:0)||int(u.OffsetE.z)!=0||(k!=0&&k!=2))return false;
            }else if(int(u.OffsetE.y)!=(inverted?0:4)||int(u.OffsetE.z)!=(inverted?1:0)||int(k)!=(inverted?0:2))return false;
            faces|=1<<k;
        }
    }
    return int(faces)==(fw?5:(inverted?1:4));
}
void AddMagnet(uint index,const string &in id,uint expected){
    Entry@ e=entries[1275+index];
    string root=Folder(IO::FromAppFolder(""));
    if(root=="" || !Same(root+"GameData/"+e.path,e)){print("Coaster needs setup "+id);return;}
    auto host=raceCopies[index];
    auto donor=MagnetFile(e.path,id);
    if(host is null || donor is null || donor is host || host.EdWaypointType!=donor.EdWaypointType ||
        !MagnetLayout(host.VariantBaseAir,index,false)||!MagnetLayout(donor.VariantBaseAir,index,true)){
        print("Coaster layout mismatch "+id);return;
    }
    MagnetLease@ m=MagnetLease();
    @m.host=host; @m.donor=donor; @m.before=host.VariantBaseAir; @m.after=donor.VariantBaseAir;
    m.id=id;m.expected=expected;magnets.InsertLast(m);
    @host.VariantBaseAir=m.after;
    if(host.VariantBaseAir is m.after)print("Coaster prepared "+id);
}
void BeginMagnets(const string &in uid){
    RestoreMagnets();
    if(!useTurboMagnets || magnets.Length!=0)return;
    auto app=cast<CGameManiaPlanet>(GetApp());
    if(!Ready(app)||!InTurbo(app)||app.CurrentPlayground !is null||app.EditorBase !is null)return;
    try{
            if(uid=="PwqKtpp9AeWdklb2e6n1FHi_Qyf") AddMagnet(0,"RoadThemeParkLoopOutStart",1);
    if(uid=="VFiGxwPZT__VymNhHvzC7lSKsDc") AddMagnet(0,"RoadThemeParkLoopOutStart",1);
    if(uid=="Ouw0TlRpJ7VSBmK1FgQowyVTAab") AddMagnet(0,"RoadThemeParkLoopOutStart",3);
    if(uid=="s5Uu8nrmePxGLkrVkU8TL8uTI63") AddMagnet(1,"RoadThemeParkLoopOutEnd",1);
    if(uid=="UqclUkIC1ITaOyKj4JdwBEJod1d") AddMagnet(1,"RoadThemeParkLoopOutEnd",1);
    if(uid=="ub8B4iFEg6u7bXEuXOJQKxkcaVa") AddMagnet(1,"RoadThemeParkLoopOutEnd",1);
    if(uid=="Ouw0TlRpJ7VSBmK1FgQowyVTAab") AddMagnet(1,"RoadThemeParkLoopOutEnd",1);
    if(uid=="lKGP2Ww2uZpI_xBZH5gyHYYgzX8") AddMagnet(2,"RoadThemeParkFlip-FreeWheeling",1);
    if(uid=="PwqKtpp9AeWdklb2e6n1FHi_Qyf") AddMagnet(2,"RoadThemeParkFlip-FreeWheeling",1);
        if(magnets.Length>0){magnetUid=uid;magnetSince=Time::Now;}
    }catch{print("Coaster unavailable "+getExceptionInfo());RestoreMagnets();}
}
void TickMagnets(CGameManiaPlanet@ app){
    if(magnets.Length==0)return;
    if(!useTurboMagnets || app is null || !InTurbo(app) || app.EditorBase !is null){RestoreMagnets();return;}
    if(app.CurrentPlayground is null || app.RootMap is null || app.RootMap.MapInfo is null){
        if(magnetEntered || Time::Now-magnetSince>60000 || (!app.Operation_InProgress && Time::Now-magnetSince>2500))RestoreMagnets();
        return;
    }
    if(app.RootMap.MapInfo.MapUid!=magnetUid){RestoreMagnets();return;}
    if(magnetEntered)return;
    if(Time::Now-magnetSince>60000){RestoreMagnets();return;}
    if(app.Operation_InProgress || app.RootMap.Blocks.Length==0 || app.CurrentPlayground.Interface is null)return;
    for(uint i=0;i<magnets.Length;i++){
        auto m=magnets[i];
        for(uint j=0;j<app.RootMap.Blocks.Length;j++){
            auto b=app.RootMap.Blocks[j];
            if(b is null||b.BlockInfo is null||string(b.BlockInfo.IdName)!=m.id)continue;
            if(!b.IsGround && b.BlockInfoVariantIndex==0 && b.BlockInfo.VariantBaseAir is m.after && b.BlockUnitsE.Length==m.after.BlockUnitInfos.Length)m.hits++;
        }
        print("Coaster live "+m.id+" "+m.hits+"/"+m.expected);
        if(m.hits!=m.expected){RestoreMagnets();return;}
    }
    magnetEntered=true;
}
#endif

#if MP4
// Local GBX v6, no external nodes. Decode bounded LZO1X streams.
// Never reserialize the map. Replace the cache ID and a single skippable chunk.
class TnsLight {
    array<uint8> data;
    uint first, last, cache, body, cursor, limit, used;
    MemoryBuffer@ input;
    uint word(uint p){
        if(p+4>data.Length)return 0;
        return uint(data[p])|(uint(data[p+1])<<8)|(uint(data[p+2])<<16)|(uint(data[p+3])<<24);
    }
    uint take(){
        if(cursor>=limit)throw("Truncated GBX");
        cursor++;return input.ReadUInt8();
    }
    uint ext(uint n){
        uint x=take();
        while(x==0){n+=255;if(n>data.Length)throw("GBX run");x=take();}
        return n+x;
    }
    void literals(uint count){
        if(count>data.Length-used || count>limit-cursor)throw("GBX literals");
        for(uint i=0;i<count;i++){data[used++]=input.ReadUInt8();}
        cursor+=count;
    }
    void decode(){
        uint state=0, op=take(), nextYield=used+80000;
        if(op>17){literals(op-17);state=Math::Min(op-17,uint(4));op=take();}
        while(true){
            if(used>nextYield){yield();nextYield=used+80000;}
            uint dist=0, len=0, trail=0;
            if(op<16 && state==0){
                len=op==0?ext(15):op;
                literals(len+3);state=4;op=take();continue;
            }
            if(op<16){
                len=state==4?3:2;dist=(state==4?2049:1)+(op>>2)+(take()<<2);trail=op&3;
            }else if(op>=64){
                len=(op>>5)+1;dist=1+((op>>2)&7)+(take()<<3);trail=op&3;
            }else{
                bool farMatch=op<32;
                len=op&(farMatch?7:31);
                if(len==0)len=ext(farMatch?7:31);
                len+=2;
                uint low=take();uint high=take();
                dist=(low>>2)+(high<<6);trail=low&3;
                if(farMatch){
                    dist+=((op&8)<<11);
                    if(dist==0){
                        if(op!=17 || trail!=0 || used!=data.Length || cursor!=limit)throw("GBX end");
                        return;
                    }
                    dist+=16384;
                }else dist++;
            }
            if(dist>used-body || len>data.Length-used)throw("GBX match");
            for(uint j=0;j<len;j++){data[used]=data[used-dist];used++;}
            literals(trail);state=trail;op=take();
        }
    }
    void load(const string &in path,uint version){
        limit=uint(IO::FileSize(path));
        if(limit<100 || limit>16000000)throw("Map size");
        @input=ReadPart(path,0,limit);
        uint header=0;
        data.Resize(17);literals(17);
        if(word(0)!=0x06584247 || word(5)!=0x52435542 || word(9)!=0x03043000)throw("Map format");
        header=word(13);
        if(header<80 || header>1000000 || header+33>=limit)throw("Map header");
        body=header+25;data.Resize(body);literals(body-17);
        if(word(body-4)!=0 || word(17)!=6 || word(21)!=0x03043002 || word(29)!=0x03043003)throw("Map links");
        if(word(25)>header || word(33)>header || word(33)<31)throw("Map fields");
        uint end=69+word(25)+word(33);
        string id=version==4?"TMCE@nadeolabs":"TMTurbo@nadeolabs";
        cache=end-17-id.Length;
        if(end>body || word(cache+13)!=uint(id.Length))throw("Map title");
        for(int k=0;k<id.Length;k++)if(data[cache+17+k]!=id[k])throw("Map title");
        uint raw=input.ReadUInt32();uint packed=input.ReadUInt32();cursor+=8;
        if(raw<64 || raw>24000000 || packed!=limit-cursor)throw("Map bounds");
        data.Resize(body+raw);decode();@input=null;
        if(word(data.Length-4)!=0xfacade01)throw("Map trailer");
        for(uint j=body;j+28<data.Length;j++){
            if((j&131071)==0)yield();
            if(data[j]!=61 || word(j)!=0x0304303d || word(j+4)!=0x534b4950)continue;
            if(first!=0 || word(j+8)>data.Length-j-12)throw("Light bounds");
            first=j;last=j+12+word(j+8);
            if(word(j+12)!=1 || word(j+16)!=version || word(last)!=0x0304303e || word(last+4)!=0x534b4950)throw("Light version");
        }
        if(first==0)throw("No lighting");
        if(version==8 && word(first+20)==0 && last==first+24)return;
        if(last<=first+64 || (version==8 && (word(first+20)>8 || word(first+20)==0)))throw("Invalid frames");
    }
    void range(MemoryBuffer@ dst,uint from,uint to){
        for(uint j=from;j<to;j++){
            if((j&131071)==0)yield();
            dst.Write(data[j]);
        }
    }
    MemoryBuffer@ merge(TnsLight@ light){
        if(light.last<=light.first+64 || light.word(light.first+20)==0)throw("Empty lighting");
        MemoryBuffer dst;
        range(dst,0,cache);light.range(dst,light.cache,light.cache+8);range(dst,cache+8,body);
        uint count=first-body+(light.last-light.first)+(data.Length-last);
        // A single literal LZO run, then the canonical end marker.
        uint extra=count-18, zeros=(extra-1)/255;
        dst.Write(count);dst.Write(uint(count+zeros+5));
        dst.Write(uint8(0));
        for(uint j=0;j<zeros;j++)dst.Write(uint8(0));
        dst.Write(uint8(extra-255*zeros));
        range(dst,body,first);light.range(dst,light.first,light.last);range(dst,last,data.Length);
        dst.Write(uint8(17));dst.Write(uint16(0));dst.Seek(0);
        return dst;
    }
}

[Setting name="Use verified local MP4 shadows in Turbo Solo"]
bool useShadows=true;
bool shading=false,shadeStop=false;
uint shadeFrom,shadeTo;
string shadeStatus="";
class ShadeJob{
    string uid,hash;
    uint size;
    array<uint> hits;
    bool special;
}
array<ShadeJob@> shadeJobs;
array<CGameCtnBlockInfo@> shadeHosts(4),shadeDonors(4);
array<CGameCtnBlockInfoVariantAir@> shadeBefore(4);
void ShadeIndex(string uid,string hash,uint size,uint a,uint b,uint c,uint d){
    ShadeJob j;j.uid=uid;j.hash=hash;j.size=size;
    j.hits={a,b,c,d};j.special=(a+b+c+d)>0;shadeJobs.InsertLast(j);
}
void ShadeInit(){
    if(shadeJobs.Length>0)return;
        InitLights();
    ShadeIndex("rdClvxHy8JgOjrNrEbK4X5Jj7V","0c6ec3298811648097cdd47826f02dfbd18b467124536a06b4a7eba7e7c9ec18",501973,0,0,0,0);
    ShadeIndex("4pQoOddIpzHQdtVNLcK3tvNvbo7","b4c6b9aa15ed5e4b7fc04046a2af6fc72d655af976ab12d9894ecbc1dc9c3406",502520,0,0,0,0);
    ShadeIndex("GxU3iOGT7Smt_Zs77TZoL8rCCa8","0b5a5c24a4c6cba1950c60f6935dc48b0c4f7aaba968cdf5dfe96a872eb333ff",489968,0,0,0,0);
    ShadeIndex("8sHSwzzzjNRUCH5w8T94sUfPZre","82041de00bc281d09f8e77b38e6bc1589428f02d4acdcb5b2d17bd6d42735ee5",520140,0,0,0,0);
    ShadeIndex("7HR4Rv5hCUnOtrtuKSmVy67bcJ0","5fbd62ddff643b3e6e7a2a336842d0e491ecaa53b2c798747bb5f74c1a9c6b0f",491635,0,0,0,0);
    ShadeIndex("_yG041avqwhMvYr7BptqG_o4ZE6","5b44ad68cab011a1c58cb81cdf0fa851394c8b6a13d3da04294a0a8ee3066818",523028,0,0,0,0);
    ShadeIndex("rlHkbV9pSPBccx1z1HVk5DwrMri","abdc0296ddd24b4aeddf4c07fb37f7ea3fcd3ff14e7c539f52e942ae7648ac52",485666,0,0,0,0);
    ShadeIndex("8M0gG9tU4iabde3J3prTbyM4wn7","5874f376b8a2e9d93e86c13cb4f4f06466241e6d6d947dffcaa7ad8f00c20119",528741,0,0,0,0);
    ShadeIndex("UPo3szSC7VUHvBQMPcaLA8P0nMl","3c94f5e7fead22cf933e62d499d52a1db641f7a4b219cb4fe43459bc8f541b33",500198,0,0,0,0);
    ShadeIndex("6Fy5gErdHMLqZLvHQj88L6XieVl","659c5f5b1253aa1f68adfb89389a19e5a15c59563d73d1a3b52a31edc1d1792d",553264,0,0,0,0);
    ShadeIndex("eCcrPpKsfMIwzKk0MQc7BBUBot4","a9b515b84cd839aa713d135fc6d1b473acd873f25d39968b408456aff0bd0545",740526,0,0,0,0);
    ShadeIndex("UZ548IRpA1wX5Tf6Age9mnxg1Gm","76f490102d66315cba1fad3061ebeea57d33948488893b91c9d280fb89dd0867",698729,0,0,0,0);
    ShadeIndex("SJfPiBMcAZh3BQyZ39SrjzEjz61","d8a7416884840308941ee3e4249588b21fdbeba9cebf04d4634630d39fbffcde",782397,0,0,0,0);
    ShadeIndex("1vVNEWkhaxf6Pbd4IkgWTYimIc0","55eda3db35b56dc4f446ae48b5b56ab212b8835a5e690f6d3c64d588015a8530",744424,0,0,0,0);
    ShadeIndex("H5ifnHfyB89K_bdSQQMLH8iAEDb","f7ebba6b37bf7b98b842ac01c3ede78cb1dd56f900695d91ac973d111f47045a",664745,0,0,0,0);
    ShadeIndex("f22AD7faeO4y9m_uoORV0AwKzag","e25d844a9f62366c204c3991300b4769e0be7cf2280e43354ed10d965de8e9c7",740232,0,0,0,0);
    ShadeIndex("Qw7um9iQoXs1gcd6p6yyzdELwCm","3c048c45f39414682a366e4a94a642f2a7354ef7abc86b3604bb17174a9e6ae5",718185,0,0,0,0);
    ShadeIndex("6uDWp2IKnHQFAyNDlqZR5N_dlQm","7ac69a13486210da7bb50b46e8a56024c6739ab61aee596cfe986f91fd5f7b06",700297,0,0,0,0);
    ShadeIndex("5ocjGecH6ndTR19tsz_SoH29gXf","db55c070aca3b8542764ac78ffa50f7ddf206f096290aa36344b4d72db64bb0b",706272,0,0,0,0);
    ShadeIndex("UtnxtiGizDCVzfJP_392mfQ7mrc","a895f44714e3601cdf8201edab2147b838f25f186d1b37053d5bff2f9413b199",691657,0,0,0,0);
    ShadeIndex("bjEvsdH1evcZyToEhqc2KVg0eoa","4496047c54285d9b58973a1842ad4ca11a79215db76a65fe7a5efb0b9c1ea152",583035,0,0,0,0);
    ShadeIndex("4kJi4x9PTLAdiqM4fCfXPPB8sGg","995c99983277de9ece1c70ac92e1676087e7b98a6a85cead2a6ce1b7b3d34392",635416,0,0,0,0);
    ShadeIndex("k_ldRH_nhe3CoUnV1ZhJLFdZk0i","272d1d78a4bab2d29b5dd2d0bdc4695ecf311bedce2369a66d17b2433da10c9c",568136,0,0,0,0);
    ShadeIndex("kuHckbBtz9V358dR3CzpP4hCqZ0","9b4d111125c30a5c9b1b5c2fee8a49d889b355c344caca520e053b6f8c912b43",538057,0,0,0,0);
    ShadeIndex("9M8RyJrtVjDL3lXiK5NG530nXS6","507944549a7f8adf5f4498bdb43fed8dcae028c271f4d3b7bccbfd87e9031221",581762,0,0,0,0);
    ShadeIndex("5sWBvjJfKr5IvtC5RWaSv8okTwe","da4588b984ca5df466c829e527a6b1e444aac8f3adb9988a7e47a586132365c8",558677,0,0,0,0);
    ShadeIndex("LpCyy9zinSGoReEUoyuEFKTWZ8e","88ad45d4d79920041e4635e8663739cd4d2ba70a77545290e94485dd1cf891b6",594434,0,0,0,0);
    ShadeIndex("sCQNGGQsH7IskJ5hzbLTqvOdJ48","3bba16f1d233bd17cf8270fb7785ab7e876832f11393220fa4f3936b51307617",588403,0,0,0,0);
    ShadeIndex("HVgVpwJhQCpDk5h0moWcx8R0Shl","f19760fad1d916b09b456acc555f784285653f2ec2ca6050afc24417e8ececc9",576106,0,0,0,0);
    ShadeIndex("Js4o1rScWjD2PQlUaABFLeUrbj8","704f819238045754bcfdbd7b7c87cca0de1e8f5acdad5a9f3885b68b11287b3b",587843,0,0,0,0);
    ShadeIndex("xcisw1p_aa6M5Tmp8uFcf3hHsph","93a2394ad36da28cff45a8bfc823c50079676616d01de8e82adf5f3474d0cd6c",615128,0,0,0,0);
    ShadeIndex("fDjbGVcMUxVtCREIsQ_tP6Cf8Yb","bb164321afbc8c804825aa28e61c7b6d3b1e54c728b45e86d8b27318519fc392",522521,0,0,0,0);
    ShadeIndex("henG2rvwIqldWA5xUXslzHqPNx2","24224df65fd23a10e9122c1a62a6b1219584e294a01f5ed85b7bf890a296d7d8",543449,0,0,0,0);
    ShadeIndex("rxidB0ge8VfpNAzPw_Em2yU3Qz2","62fffd407624e0d297a33064f72cda149f6e295a82232ddc31e9541e96e144c9",575954,0,0,0,0);
    ShadeIndex("s6L92Rb0swZ3Pp_URZybJu7OS6a","fe96af44aafecca8284c5c21363fdd8089294b9dca181693270143b044e21d21",561841,0,0,0,0);
    ShadeIndex("0ykfSU0GfbpTQKiOcPjn6oWu73i","52b8485f903fd662b509681788e3d67a0fdd7c8909118d54ebdb7f33c5f9089c",550198,0,0,0,0);
    ShadeIndex("AyDRoCpQz0yOpM_JstgHUgtKkx4","0e61a521968bd46a97fb41204bf251331b461afa7b2a314a6d352134668b18cf",510719,0,0,0,0);
    ShadeIndex("Go_VlGNc_jz0cBLbFh4pwQEDIF9","0d3b759206a97fed4e496063a4e6c8442e34d33c9b1ca2a95caa9884d646426b",463488,0,0,0,0);
    ShadeIndex("XJWjiRyWxaxq5kvFBSCSxy7D36k","abf3731a7348aa9771ea451efc70c49130b4e8eb0a5b3127438d1ed5a58f9ab7",545183,0,0,0,0);
    ShadeIndex("ktePhBgAaIRi5zle_D1tH9bF3el","487b341070942b57e175a964edf9499e94d2770ed493b9c184bdbf8a14d87e3d",564863,0,0,0,0);
    ShadeIndex("XUuBzeBgKAx0m6MMstYeTuWZGdb","a884e44593d939bfb29abb17a706a05126795298790439528a55d4547b0489ba",522872,0,0,0,0);
    ShadeIndex("JxiYDFatjzBr808xEJ65_HnPeG0","daff4c3038a05c4a54960fcf011feca1d912131d36b9e443521c2f2cd6084c2a",523574,0,0,0,0);
    ShadeIndex("AcMRh6x4gYXUXaIb9CDnnER6tVg","091e0130ac2ff87521e404bcf10cf688eb16c048b89d49cef5ee93d614628989",538688,0,0,0,0);
    ShadeIndex("xLiIcdqfeDD0uFdt3GeggXEOkuj","e5efba6ad11e3a586949136b72c7483136e1fe2e651ae1d44acc6be5dd56d986",540999,0,0,0,1);
    ShadeIndex("rLLj3npQ1D1cEMXZWbfXISizwJ4","dc7ea4931c778aab49a2de27e970c156adda296de27626df199aaa9555554455",538705,0,0,0,0);
    ShadeIndex("NrppF0G4ENEI9_2V627dPZb0Ii6","0c563362979c3fa70b3ee00fd52db55292ccc5e0de7d4db2a5ee22388515689b",462652,0,0,0,0);
    ShadeIndex("RiJpMl2LotrqAO7IjGmIY2BOKHc","dd7c17e67ccfb236f1d7e6b12a03eefc7b0bc574adf14e5c38a7402f7f7a3e60",526475,0,0,0,0);
    ShadeIndex("8TyNQa52fxTJqu2_fW8OEWsxyrj","e6416edf31ba694dcc8326385e0916ddd3a130a04f889178130d21cfce24e007",569083,0,0,0,0);
    ShadeIndex("KmIiEIrVpxz7vTwQH7HYiXzpd0e","293ddb5a3487d140bf72e8abba62a40c850a328ea0a4dbc6bb8f78787f302d57",499764,0,0,0,0);
    ShadeIndex("jupNQq_K0bdHpApmLTv0wXfbPU4","bfd2f86ffdaf01839cca8772b6d1231f7758c13566ab21cbc50338cf0c1f5971",575022,0,0,0,0);
    ShadeIndex("s6dFCATJeTorAgaGx1GsAw87w7h","a3deee59e9397d0711541caba9bea98a1cd22f6bf8ff4c33ce2d4d890dd55ba9",723414,0,0,0,0);
    ShadeIndex("qqO6v0Rvm81uUkEjgxBwLKe2V4b","a469417d812412f12b7ecd5978bd9d511ff81bbbdc9bb5450325806c6e22caf7",710984,0,0,0,0);
    ShadeIndex("Y10UpwaCJveiJ5z9I0gf9Uezsff","47e228049044d541f5012e7034ea0d61a8a8b046297d3c9f18605d5756f45c10",660312,0,0,0,0);
    ShadeIndex("p3W9LavGCme1yzu59V41sCrNRUa","1f166dab7f1cc20fafdbc3f4d3ae75a496e501e0915d5dd8d3aa38df11f504a9",724130,0,0,0,0);
    ShadeIndex("W3jwefo33f3pBomGJCBaARYp1sj","ab1741945605817c06c99b317a4dd850fd0883eeaa29fc7e11ebfde9bc6c7888",714582,0,0,0,0);
    ShadeIndex("I8rEh72b5HUhz8i2KFZIQ8mFdbk","05d19353d3b7840aff0177c8a5b6bffdb03ec7235867289587a8097e916807f3",732420,0,0,0,0);
    ShadeIndex("xmKHAzTZ8HjrYvfmtU7erV0IBzc","ce66748df0c745b008598700fb45a1e0b13c69449f645f4fa8b3780442bd14c9",667553,0,0,0,0);
    ShadeIndex("IRmdgd5tv7BTt8rE5t8RylH5gnh","252875c8b061acefabd4308c2073e9d5b98a4dedeba73e2ee72a2a3e379f3a07",642711,0,0,0,0);
    ShadeIndex("68CLItIO8_sqVsnl7qT5xG9Igra","7a0f2069cf2f05ea0beaacce38583d0ab4f6856431bc7103dabc4a436e121bb2",720611,0,0,0,0);
    ShadeIndex("cMk5cGK5_nt_FNWBhHLbvioBKg7","732fe246c59e8cff3948dd0fe055e5bee1ddddbcb2a6b1763509f8adff8aad6c",785158,0,0,0,0);
    ShadeIndex("YK2ztzDHWI9qpOONtiLVLZPhqef","d4175d5fe9822dd62d79c31bb70cb60e21d0d5fd293334dbacc6d64681768d0c",544451,0,0,0,0);
    ShadeIndex("phd2Q9GmnZq69LW2YiJp6MpzkNa","1cbc4b0cae9c8c051dc88fdfa5f56c0b28cc3fb263e9e7465287b6e2b32edf26",625261,0,0,0,0);
    ShadeIndex("0zHGaeC58PL1ksbwdORokdfm0I","4e993ecb16b022fcb5bd72d22a50a32bc61336cb24af0c83957b0e324941755e",560998,0,0,0,0);
    ShadeIndex("VXVtXk7dtIaRt54XtKWHcoBWyR3","97e8a55921dfd2a8a9b4fc9d19143b2fb574b06c409899539ba1b79ed6bf0c05",597546,0,0,0,0);
    ShadeIndex("GxzE7f6ypuEPBtP6tDPg5qS5o_6","bb24260b02ed49c01162aee687d5c021adaa55a685ef024e2a504901910abb45",563569,0,0,0,0);
    ShadeIndex("2WigIMH1hGIJVnIWvfp9sT1UhJl","2e0a5aea29e1c6189c04d0d17f0004f98001a40d6928c918cdaa47ee20aaa223",540258,0,0,0,0);
    ShadeIndex("TH0qjFPePDYjz3TT057I_JFUhm7","38a61ab62d4cecdd865ab098c54c397947fc663e4b78c6d3489f38308b642497",561058,0,0,0,0);
    ShadeIndex("thzM84G2xoepxyFXhfb5VmfDIB8","e71057016fa0b8ea8392095f298e915bc2c3cc4937541b86ade83b2c03e3c312",529499,0,0,0,0);
    ShadeIndex("jawsnMJtJHjgZN4YOlZuaBrRbke","7070794d9ca4b932968d18cbc6ebcb199b60f3aa4f239e5ba22f0725dc430bcf",584972,0,0,0,0);
    ShadeIndex("s5Uu8nrmePxGLkrVkU8TL8uTI63","5f71e62fb3c7e8ff4d1325d279f8f5f3930a26e049497e16c7f10ca26083865f",570064,0,1,0,0);
    ShadeIndex("ncYEHjNezVgxx9DZp8DSrckBlH2","41eba28a644a36800f045998ed1fbf7bb8e2839f65de8d53f6ddccbc0fbc5919",562830,0,0,0,0);
    ShadeIndex("gKf0qZfMpc8Cd3ZxCVgzBmjGtM3","c676abd4dc94ff7eab5152e4814eb7e2df1da5c419d6a9257ef7e92213218c78",625050,0,0,0,0);
    ShadeIndex("LsPtRMnE_Or73URMNncjoO2mgjd","44f633ab294f546b0b71f015bacd4b1b23983a26c451a9c7f6edb48bedb7c40d",640830,0,0,0,0);
    ShadeIndex("BnAOBU_K39tq5htTW3ZgT3BMuIb","99fc0d97c5e5d7a511f57d6e1f2eac4f4548f3f46486d9b47508edc4bc1d5861",586681,0,0,0,0);
    ShadeIndex("2QTNxKnWoZAF7s_8_575laDM9X0","7b32f4cda091fc53555757b2c612791dd7f4e2dfc18cae5448773ecae63aab2f",531699,0,0,0,0);
    ShadeIndex("Vkvy2fdI2uKPORxZc9G6xJk8i0f","a42d5bdf7685fd183acf93ce11a98f6aa29c0249ac52af92d87e1c8fe2802302",587592,0,0,0,0);
    ShadeIndex("IKqb2swC6CcHFVatZHrgFDNl_X6","e9ff86a47a347ed5eb875d3e5fffd2a9dc353e7b2405cce9d671dfcc0a3ebd8b",577127,0,0,0,0);
    ShadeIndex("9hHto2CJxyJnJyzPNrRpzdxw4Z9","86bfd7f3943d31b29ded4b9bc05f91082cd42ce63d8a7c276e988cbec4cb9e5f",614420,0,0,0,0);
    ShadeIndex("VezskkwkOd3v3hdmIsTPLHxRqJ5","247a7f12f0a97a4d030fd117ad64ff010f94c536a5a4f99b8e7398696b94810e",503886,0,0,0,0);
    ShadeIndex("W5yu8oAEW4mGHyTw43lSBNPH4pi","b53058321ff0704317b1cf1ad40561596812852e040f858d2ecd90b4131d0225",635292,0,0,0,0);
    ShadeIndex("9iktGoDZvhqgc_iYLcr9Kkx8E26","3c6629cdfcc1207a0acde4a274eb6c0866c5fdbbd4adf7bada1873ccd8b40823",531510,0,0,0,0);
    ShadeIndex("EcChHIU2xYtOssAfnDF_spESSj0","a26029f66af97f3ad5e1e2fa081e9069c501837c6a50988561638863d1463cdd",670584,0,0,0,0);
    ShadeIndex("25DU78NJvWNDoGL1UDCFhah3NIh","7d0bc1c7209ddd0b5cb3c497132ef2883ff7e9fe061da8e64be4b23afb620629",627871,0,0,0,0);
    ShadeIndex("NpN_t0M_LwwXu8vDpXDO1QlPmC8","21eb90c9277d20460fce3f77bb1a48981dc767ad76c0a3127d4bc70b8249c2b0",508113,0,0,0,0);
    ShadeIndex("2HfsNUIdzA2guwQNaB7iSLrfl4n","18803dbea0cf04d3365ab7f728053d499ed5ac543cabe7c2759ff59fbe2ee613",560080,0,0,0,0);
    ShadeIndex("_EgvFFkMj9gCeQ1QbxXuRK41ymb","69bb5977491d16b691f0ddbb4870c804569846e629340b37308ee98f0add157a",511138,0,0,0,0);
    ShadeIndex("otZWINTIlOi8BvYd_AzSJuF9IJi","95fdb729318e36d9e7a39b8de30d237b14659dd83cdf76f982307e030b04d091",572179,0,0,0,0);
    ShadeIndex("hnba3puzPxrQUojy6yx4szecsRf","dc7a5f543b2b688f74dfcc47c18ff0e36106265ccc5249a451bcb4bf13ded0ec",564636,0,0,0,0);
    ShadeIndex("9ikInR9LycTjz5zc7XcI19RzhTj","c3610f0685a6b64f49b16b35a1edfd967450d42e4e91185298d137186ad5388a",534940,0,0,0,0);
    ShadeIndex("aF7sHBuQQJu4rlura8233lPeCS","22548dc36f62c094f71ae366ec9fce51d3c9039dd56b1a7fcdeded429e6f9db0",525732,0,0,0,0);
    ShadeIndex("pi6_xX462vMw9fgGYh2wL3W1_39","4437d03fef63d1b3ee38e536da48634673bbbb53bd1575830037c0412f0d25fe",751187,0,0,0,0);
    ShadeIndex("aLoHM7GbsVUvHnqda_4_MKGlZK8","12f5ce55a3f204eed3252df339ca2cfac3cbb0ebbaff627fb36c3a53bfcda937",714271,0,0,0,0);
    ShadeIndex("2Cv5wxzkKW4MFnF3RmxHiV7Iv4n","8c1442c6afcc01dca3541cccaf24e6813c6587c73f1a154172622026e298646c",652947,0,0,0,0);
    ShadeIndex("KyjT3_e9DsTPYUUnF3COxzIXNB","204f35279f9174b22e3780cb0c88770c87bc4eafa9d902669c3e448e260023ba",742757,0,0,0,0);
    ShadeIndex("VMd5bbXY58N3fm_WwHJor4iNTb1","3e9c0457ee5adf17665491188518cb0ac912107f705b670deab521813fb7d305",691193,0,0,0,0);
    ShadeIndex("PAgMsWjqkZaNw91Rnu6WuvNt462","42dd31ba0fdf1b1aa794562563c31569336cdb83c51cd1e91d4b75c36755e57a",774534,0,0,0,0);
    ShadeIndex("aOpJSZ9Yoxh13tEjXzyKax4UAQ5","9532e7f72cbf2943ae8d0653f3069e8ed04c4855fb3706b6b74cddc44da64226",705557,0,0,0,0);
    ShadeIndex("CboRVghJtzOcAgjUfXRF1w7vKbj","99298e2a068ca0aa5e48f65bdcccab48a11a25e6f8047af4d19a9131f2ab4529",752109,0,0,0,0);
    ShadeIndex("iY1GWl69R9BssG64t5tyNG0FtR8","723f7d4eab358251a2982a263eec8554336f098e9be01413af65f5509ba7c6af",773151,0,0,0,0);
    ShadeIndex("VnA7wB11l7UjWYZ5uZGkuNK1_d5","012efbc4efae7e64c3a5a78aef09659ef01b0ff90b9fe7951f06bf2e5a9caaf1",796392,0,0,0,0);
    ShadeIndex("TDQAaKRbvHzDx4ZmgjWre5v9nke","3b09bbcd59c753ed44cd279b5e46bc6f6b9726ecb881b37474b397e8bde9f0b2",598722,0,0,0,0);
    ShadeIndex("qKsesW_pHxeyjJcmksW9lp_YSFk","a9f624db75914aa4d636b8ed852e05252e1c35fa8d3d37f26559d57a6d6033d6",598951,0,0,0,0);
    ShadeIndex("eEzasoebsyEdq3_o9PHhCMXT3p5","6a762e589fbab8716cf15dc92eced93401b2007b0147355025692263ad1f114e",609569,0,0,0,0);
    ShadeIndex("UqclUkIC1ITaOyKj4JdwBEJod1d","084f363f7df0455151e5283425be331fb6817b6ec6c7d25924b2c4c09ce7df21",578377,0,1,0,0);
    ShadeIndex("Ye_5gMpzhv9hG9j2a4E6EKmTbq5","ff69a2ccf8b36bdc19dc9d77127aa1d6527c1a8996872e66d1f5fc30d875dd54",582579,0,0,0,0);
    ShadeIndex("FS0m32BradjHWWbKkLdHpX7YVkm","5624166d4f7e37cd871639b265c7b23da4791a9c2de7b9ce08dd1462b7840021",546731,0,0,0,0);
    ShadeIndex("AciwOlVsLPm7j_y4cr17cJw1yfh","a6b0fbfdd784fab333a4fca0406fda639de0c2d1c0fb214f71eee5f7f1b37373",614807,0,0,0,0);
    ShadeIndex("Zq4c6rhDBY9RjOj0k5lVQSQRH7i","9b4a558b2a3615f027932fe111aeafc4338662aeef4cf13bde297ee60f69a419",607914,0,0,0,0);
    ShadeIndex("oCAbM52wUJDdkvRax1Xs8RJXawa","f8db9d9e2e4af0305a88a385afbe1e50ae679289eb99fcd2ff3f97d65cc300ba",531667,0,0,0,0);
    ShadeIndex("Q2a4rGOTCBy6_EdbY4mz7nEEKsb","8a5c89c5e0594ecfb1107789d3a7004d08b887547f15584e92b0898be985f4dc",603917,0,0,0,0);
    ShadeIndex("WfjkN4bMFIYLRzXiQ6KCKsqG8T8","7f9ac5f93c2443e5ba1c71c7f31f5720d87d1c735b324df0cc0c6ba9de74cacd",557751,0,0,0,0);
    ShadeIndex("dKbIOFSXb9lUAPP0CnadyOzvBN8","e4868574a435eaec5769c3b793a814a50ac6b7b4ac590b90562ee4924b32b63d",590525,0,0,0,0);
    ShadeIndex("7EGpoJtHofcOpM39m0fAa4oucA3","84ff234c4ead0e99936325bf6ede4c260bfc4d9366448b89a27d216d0bac363e",554534,0,0,0,0);
    ShadeIndex("kyNTF8rUiawHEdr0QDhGC5b_ldb","1661109d2c6082174df4756c5a087637295c402a63a13168e445568095999d68",564033,0,0,0,0);
    ShadeIndex("7BiKpnhW7BgNNucDgIAnFighkFa","28b673c1bec30c7a8a9df5799a9afd73f776ceab2ceeb7a17321e767fc049319",534884,0,0,0,0);
    ShadeIndex("09AzYGtROh3KKMGwgwP2kCDIgam","5eed8fe8d929a6b4d437a0912101be6bc06b350ffc3f4c2adc0bfaf405e443f6",567487,0,0,0,0);
    ShadeIndex("CMPwpo6HyuVQF_Gc6XsTm9bckJl","dd60ddb8a8971db7f307681850b1c58554167a5d4dda5607d350ff7859bc113d",595310,0,0,0,0);
    ShadeIndex("vRgJ2dDyan8TWsZ_S9hSj6Ec43k","78de020be2758e820393662b5adea542cd3f19482ce337bcf60e89afb82149b7",604440,0,0,0,0);
    ShadeIndex("_6xGeek0C7AI1LwKjwK1BpTIbKb","e83313b6f95393656663ebb16132f52b80446cef289d6fdc955bb4bfa8cb7104",542141,0,0,0,0);
    ShadeIndex("W4iaUP7IyYxcbDOjSXYVjs9On5g","20199efe25cef13711ea815af1d769c08f6686e7c6db18deaa649360a13eb5eb",591980,0,0,0,0);
    ShadeIndex("tKBMYOyD3Rapb8RDlJYdpx8APn4","4f3f50027d26aedf3bcb29f7db604dc3bb4aa11942a01c61df7fc38de46a5518",611742,0,0,0,0);
    ShadeIndex("1R0bP4J39jbsO8gNlY3FdLUCcF7","762db3724842e72046c6515f0069466a420d54d4f1947f310d3ce19bd7db4c1d",556294,0,0,0,0);
    ShadeIndex("6kdKGzEKMWr5WxzHWalcMIxluxc","f4b509b1d1a42fcc219e1db72de771664df4f91b573d5651e10c8fe67cc7d752",577116,0,0,0,0);
    ShadeIndex("jAAKFqE6TaWBEs46CxPrRIUxoVb","21a18aea0030e428beb475254a1d9b4fb0bf634ec5cde656467c6ba400dba54a",561930,0,0,0,0);
    ShadeIndex("Xs9DrZBjJRBJxB0u3A6r2oBZFI2","95d8aaad9ab3f42daae52b1b4b48aa990e6c7f70b5ba18f48f6ea6e92753bc88",642765,0,0,0,0);
    ShadeIndex("M6nANSdZpC4vw4g0gycc_S0AWsg","e793113384f3a40d4dbf70722a1837d4e02b55f6fca020fa23f584e3f306e936",527876,0,0,0,0);
    ShadeIndex("j5zlqFpy8Lown4u0nNc6SwJd8Ic","16a9c8e8bb6b8d01ea46d5886110ae2e43c79ad39fac83a38e65261acf3c13e1",762233,0,0,0,0);
    ShadeIndex("v_s57SqzQsCA12W5zobKGE4EQRj","1fa736b8b596084539f241cb85cc622675398da757612eb0c809624bec5dd4e1",535320,0,0,0,0);
    ShadeIndex("HO_Zz7870O01sZAlJHzEsEwuXDi","9c4159084afd466ee55c99f005e267979dcd83abaddc9f94c660a3d977c8e058",520039,0,0,0,0);
    ShadeIndex("2YGj98HUSuraSUO9Mvkn5WxIIea","578f8837bff4d09c727f35041075853bc2644bce3c3c41c29adacf1f7d2ccb8e",547777,0,0,0,0);
    ShadeIndex("95GEEYvptuvUUeB80veyvItKFkm","8a3f9552431022ada451c5cc10c456a0e49381c4e7b9cf20acbc2fa57f2a8c97",782709,0,0,0,0);
    ShadeIndex("HVJkqdqkiCO6H6R_bDBm86Ndyog","f6fb6e7068e254745c0b7780ab14a27c70000d3129b63d564f61d585e963d142",640990,0,0,0,0);
    ShadeIndex("IQDPlWiPHbYfoH7LpU7j3qw16hg","41e4483f4a9778ce96abdcb3b4faaf680dfef14fcda6f908d94c05feea73c082",752004,0,0,0,0);
    ShadeIndex("7X_JzSrO96GImIpjyacthDRymok","e973d2eba614548f71a5934eb2eaf45e83ce705cf4ccbf4ad8e2749fd20bc05e",655412,0,0,0,0);
    ShadeIndex("N7Ex1NP45Q6cBD_NYkfzSf7X0sl","1ae9d3e15b78a1c16a95c7df022102414799ee9b913aac83fe8907f339478b86",711939,0,0,0,0);
    ShadeIndex("7HP1tdkXl8ZMLGzw3csSkLVCsni","1ce5cd62f1f315bada8e949503382521803e20f27df437e7e40b7f299422367c",766552,0,0,0,0);
    ShadeIndex("GZaxZgUMMRkj7VNnSetTPp4ccTk","ae27caf777292528d2615c6646928db775a08f531ce4880925fc668acf106b94",705198,0,0,0,0);
    ShadeIndex("Xr_g62st9RYzdspFFBU_upTg3Yh","f0c963216e87e0dbd93e99752db24a940e39fd39debd770f206d149ccf7a9afe",681869,0,0,0,0);
    ShadeIndex("I6Po_3kuiSpwoihp30JLERM5B9g","c1ff52355bc7c05428744f4854decba6221f5c902033289cab3db7f673aa91eb",776687,0,0,0,0);
    ShadeIndex("3SHnlC14e5tS_bA7RWvqawear_e","89af837f3df0f6cb07533d87c1aee3fb4dd03c27b8b478ab5ed33c434ac390b0",795013,0,0,0,0);
    ShadeIndex("sMUGuODgGHV34seWn_kD5EUcs2c","933468036edb96b54deefd44b73b7ede267d5c2fc50631252208dfd09711dbb2",639522,0,0,0,0);
    ShadeIndex("rig31CU2M3VKnLPiq1C4I85zPkc","004a2f3dc98ce50dd94108dc8b3b09f6367522ca7137958abfb1beb681a3eae9",572858,0,0,0,0);
    ShadeIndex("AbgK02nTIcpUcsN0JSOxDRPUCGk","dd7f707e37081eb63c9901aca0216640bf2059c6573632a13ca7f92ba51fa168",606718,0,0,0,0);
    ShadeIndex("lKGP2Ww2uZpI_xBZH5gyHYYgzX8","b6a5386d540c9b418f2bc4f956907e0daa6b65f920054cd39bf6168bcbe6b6cc",618919,0,0,1,0);
    ShadeIndex("GZ26lCDCvjgBRj6d_ANl4fE5Iqf","b06ae0ffc80132efaac91419c1ab4f5a64f50d5b795238929afa8d9ce7a9c7dd",649123,0,0,0,0);
    ShadeIndex("1J_nideio5QbS3MbCVR8_yiDEK4","73884f47c9c957ba24a7eaebe420f4922bf28be2240a8a796eea14e8c1799e70",719646,0,0,0,0);
    ShadeIndex("LRW7aJL2ZnupWCQfaGKBHCycbFh","9fdf9f9505024bb8c2d0c49e5722aa2ad73126a7e9078bb62354d72a9f29e8f2",614067,0,0,0,0);
    ShadeIndex("j_YiZs_L0T9BXoIs1hLggtQCff","7ab378ac6390a7638f0566cde78a0093647f207029869e92e920b77e5ae48198",627305,0,0,0,0);
    ShadeIndex("FxN8Yy1CHKMCmrNeGrELTVYJ2Vd","82b6f86fe17d52023936c17f59dba554e6a0769bdbd4fbaeb26f2b7080962df6",594663,0,0,0,0);
    ShadeIndex("oqrrUzNlc3S6wz90XIt7qUl9282","5cc6fb2399d6120fc687f548c6f0304cbf60f0c5a9f1b652e07d0973c0715f0d",612039,0,0,0,0);
    ShadeIndex("OnGXOutJa6qgUs9HUt2lieWuqSd","cfe3099b158ba14d9f4cf46d0be9c2e783b7f959714674e64929d949418dd10f",568384,0,0,0,0);
    ShadeIndex("CA3gAh1GsPIiiYjX7WpkSSXVdH2","a8db659492fe0dd4d83dbda238c134a912d87ceb6a5f92ebbe5659f06e08cfc4",647366,0,0,0,0);
    ShadeIndex("xypQ7MiV05aoZYT1vL0iPCoEeWb","9a08069ef769399514c2b400619dda787b8e94b645de10c8d1653f2884076712",634435,0,0,0,0);
    ShadeIndex("bM8rh9VI1pbXEek3x97PakR7sGd","4fe76586d682048fb1540b9df2203f5556f5894ab589f3558bcd6317c3e2f8ed",590483,0,0,0,0);
    ShadeIndex("3Nmo8NclUVIpuArHee1OJXd7q20","07cd6de0b0281f53317699aac955df6df6f3042e7eca86ac48287fc9d2721c46",569012,0,0,0,0);
    ShadeIndex("krRxqqA4Eh1iwKShrn5vRJ0M8H9","5e12ed868970d2d4dc36f0e7384f515cfb619c241943bdfd0dc86e6ba3b6ed89",602651,0,0,0,0);
    ShadeIndex("pi0FmvZmr4FT0EkL6fE34ZRZPVm","b9587a9464c153ef4422c30a2b91a534964628ec9babcacd180a0641bedd9e6f",679195,0,0,0,0);
    ShadeIndex("qDpi8mz5P2eCNVOkfvisn9Z_M9c","4c3bfe11744062b743f58b7e74bc74e035edd164fcb69ad8164ab35654b954c8",579748,0,0,0,0);
    ShadeIndex("iIWN7PexPNxhGhCKkVmk9j3pNYk","e39d6e4d4bffa0c2f751c89b7bd874016b58cd3d5d8fd7e58d3ddf4eefb79d28",577538,0,0,0,0);
    ShadeIndex("dArDGtfYQPte819UFA_35c7Jpgh","459f4a87bd11023b2fcdaf97017dc281824924597d5fa7929a8d204e36426d24",582742,0,0,0,0);
    ShadeIndex("EH4nf8VXv6fAXLdhGYOQz1LM3Tk","fa03d8655fa7437018c24e8f011b20161b2a73b3ee2013071cfba58052ce80dd",624987,0,0,0,0);
    ShadeIndex("FMieDDGOAwpXVisGRaay18HPu70","1b51e82e82fb3ff7bed157982f5b4c3541a4754596364f2e18979819721f842b",560304,0,0,0,0);
    ShadeIndex("KyAXpFpXuUVDZQncN24VLniyQH0","eb75e5050a4dd8197afd9401abd130a7524c082ce2dd31129e78549a4429c5e4",558744,0,0,0,0);
    ShadeIndex("FhcfV_F66ez3v9zTIPJtZz_Qxte","b17a75f2960e3b7874841a3ca109cbf9f6a01d561bd4ef76a7e2339be1c6d5af",591836,0,0,0,0);
    ShadeIndex("fDUySVC83qgtyKd3tAKbyrUTCyf","c9f47bfc389472b57ab9c8c30e31538ded84f57f7df4e6f4acee365773263821",590397,0,0,0,0);
    ShadeIndex("eho1V0npoKPbLZMeqhT20WEXcx0","bd12d4e472509cd66c5508bcb51492e8f234aa254b9c89eef574b69ce4b7ef44",550099,0,0,0,0);
    ShadeIndex("FIweya9BFNlLe4QayGvDZZeOJhj","cce7ef4a0f13191036f3d3efca3da6a58027393ff3a9167ca31843413dd2e92e",494372,0,0,0,0);
    ShadeIndex("0nJCC65KDq8wEnu9r488Z4KdZXd","1b0fbfe3d6538650920b136c4348abfd2ab3b50ddabf9862f524806353a58b84",602089,0,0,0,0);
    ShadeIndex("MJHMdiyUVC68MNPVV5hwWE6CQX","2fcd6ef710d15935ac1f39c22bd4c50cb4b00690fa83decbfc8bf324741b8685",508443,0,0,0,0);
    ShadeIndex("ipm7ukiOrMineS1aHIxghCfkDA7","1e8b6df2433d72efc4510b65766a9e4172949a0f7af3315c917208dd2a87bbc1",579234,0,0,0,0);
    ShadeIndex("LyfHT_vqdDTeYPHlVeqcK0orbj1","67da555585ef37a57e640074bc73755fcdcab00a78b62f1409011a28858adcf6",694976,0,0,0,0);
    ShadeIndex("bmJW8IhHoQiYAwoQW81chlQAr09","cfa11f712a7709ffd0cb69d3f7f69116995297671f9798a9fc3fa439e9f8bb62",762594,0,0,0,0);
    ShadeIndex("LsdRidAAMcDiipSpjRw1GuSRkr7","91a13d751bf09d5f166ebb17d974f965b48796a9aecfbbbeef4f899bc2073297",715944,0,0,0,0);
    ShadeIndex("dCDzG1quVV66HoXU5kgsWNeML0l","e6e99bde9b269df3d631d8f8bbe456ea7a1e83c1c31a3aa12ba5a56b35e87051",674218,0,0,0,0);
    ShadeIndex("F2X_qJtLTsr_Ybk7hSk7Vpt2_p9","343390092abc06373a763822b49454fd210cd828dcd39132815e530c01711066",769814,0,0,0,0);
    ShadeIndex("Cj4TJm7Je2zJFxce3VArh35c35f","c998471485067e0b8dc11f1b7e229a1b488e096b54806038d56323ee5f675404",765455,0,0,0,0);
    ShadeIndex("f_6_mQuDIqNeJLAlnIAlC9c45Og","efadb64776eb0b0953ebefd618d31f9f0141e662a72577650a19cd3cfd464919",766218,0,0,0,0);
    ShadeIndex("uksTK9yxnXdE7aKnwKhJeoxYK7l","5c14ba84faf61dadec5282e0489bf0d160a28b7c2dfb6cf85dad6e978139fb29",676643,0,0,0,0);
    ShadeIndex("1SGJVgDg63R4pE3XWKrUsbc96Cb","54cd978b5d6510a1127684229200fa2b771c45774caee47fe8c7595f75648e23",628165,0,0,0,0);
    ShadeIndex("Gdpm02uXTvSLhzbA2yAF3MGyrR7","72c0dd27de03d34a8cc7e851992f59c2f182774af5b1ed1aa448ce2422efea70",773678,0,0,0,0);
    ShadeIndex("tdSLUTsyERwEz5_kF89jZob1dnb","b7eebd6d0f06ab18a5ac65af1ae2d834aefd424fc84e0b21e51b07b9e8ea7e91",656069,0,0,0,0);
    ShadeIndex("PwqKtpp9AeWdklb2e6n1FHi_Qyf","703271b1c711a7f29324f0ab32768e4ac418b1f1bff2c400411a04f8fa1a0fb3",587610,1,0,1,0);
    ShadeIndex("o_yd_otJJyiMXYJ1FTWCbPpVOPm","9e14f27924e77536d7ada2e356d4fea98fe750dfc97d675b63338cb5a32d6342",617956,0,0,0,0);
    ShadeIndex("dZrC7tbSLf_gd9SLuVZlZoHYyKi","5fa6de76bbb4e113607ebc61233c3392e2a5ff0ba4364167e31a71ab34b19132",687769,0,0,0,0);
    ShadeIndex("ub8B4iFEg6u7bXEuXOJQKxkcaVa","bda3bcd37c5d19f44d5300b72b67b19f4e3f3b830d98575dc43911015581dd12",649292,0,1,0,0);
    ShadeIndex("BBJ3GDjzvFRWOaD6lDSN1OfGnv","8fb533ce01bf7c0939117af8d8e40790eca8e7531b2d3d13d5e762fb85ee6531",584257,0,0,0,0);
    ShadeIndex("fDgNq0jTJJe_9uOwa3INVr1zGR9","487e4f8c9e9d51294e0b9f1e66392b3b8b6bc28eab28a54e0c1e4dce2606a0df",627246,0,0,0,0);
    ShadeIndex("VFiGxwPZT__VymNhHvzC7lSKsDc","c70b7f9b928d48d752b51b1198022324fb571a8c79bcbdabaf130db7d46bcbef",668532,1,0,0,0);
    ShadeIndex("CyzK3bS5J6lCY_RvQMORI4DPYvm","6f9e6255bbebc60fa49d88f93fd2df869d9fa771bb040e4fdf64a92d5c1d57de",659279,0,0,0,0);
    ShadeIndex("Ouw0TlRpJ7VSBmK1FgQowyVTAab","cc6438833d798ad732e4fa092664f78e2d92a387d924e49f0cf9f3bcab941e73",644907,3,1,0,0);
    ShadeIndex("yl0KhVnZE_mrmnFzGaIX4XLpw42","6bc335b3a63155804abdb02ed8af074fc3a2f623cf510da78c2f6ab4c93022ac",625486,0,0,0,0);
    ShadeIndex("zCi98ja74OipnR5GwwLokbV_nf1","466e800dd3547ab90b410ac06ce7c87c1fda2b82f4a17eeaf9214be66fb8996b",549340,0,0,0,0);
    ShadeIndex("UpYkn8JFC5kioxDgK9clHp_hERd","594777533c19e667a83327cb53bab414159da21223f56e0f35dddca90b33a4d6",568405,0,0,0,0);
    ShadeIndex("XCfmmnX_M_ctxfHt6anW_Ytukx5","f4f64bf80a81be1bb144fc4c05ba146b598c82d7351a88e87c57a3f5bca67c55",621529,0,0,0,0);
    ShadeIndex("C6QTj4DgTst8hekMPxMG3Sr9TF3","51adb766958e3a1f29cc1737656715a00760ca4c5e7721bc5bdf6c0bf9b3bb9a",612416,0,0,0,0);
    ShadeIndex("dTDcCij9duFSlYgAycE__0VkHu1","850b35be5e185aff79d821093263e5e9632eac0bfaf110dcd1c9c33fb2a4f50b",680939,0,0,0,0);
    ShadeIndex("Iw89lemUd0HBXx2RAcOGiabSqm6","8d1d9a323ea9c8c3b9cd44bee7d56020cb0d52ab7c21d55015c770b5d1535ef7",677859,0,0,0,0);
    ShadeIndex("alILbsbtcdzR1bYJDDd36n26MGm","15d115cc1721ba1932deee29d92c0972a7a7cc3f03afc5a016f7bd3f97ed4c63",556397,0,0,0,0);
    ShadeIndex("gXrH4ISiKX2nqFLn7xKdwe8u369","a1f2f00ca79332bbb4255925b7a5bc27c89501b1777f45c4a64dd00bfa5b9ee9",507338,0,0,0,0);
    ShadeIndex("jV1HYr_Vp3uijy8jgaC5TkHkRs","aba98c94bacdcb42461c8fbadd9cc68b6edec81fc2ffdb2b7d8d06e359961452",605278,0,0,0,0);
}
string ShadeScript(){return "#RequireContext CGameEditorPluginMap\nmain() {\n    wait(IsEditorReadyForRequest);\n    log(\"TNS shadow job \"^MapFileName);\n    if (MapFileName==\"TNSLight613warm.Map.Gbx\") {\n        for (I,1,90) { yield; }\n        QuickQuit();\n    } else if (MapFileName==\"TNSLight613check.Map.Gbx\" || MapFileName==\"TNSLight613high.Map.Gbx\") {\n        for (I,1,90) { yield; }\n        if (MapFileName==\"TNSLight613high.Map.Gbx\") ComputeShadows(CMapEditorPlugin::ShadowsQuality::High);\n        else ComputeShadows(CMapEditorPlugin::ShadowsQuality::Default);\n        yield;\n        wait(IsEditorReadyForRequest);\n        for (J,1,120) { yield; }\n        SaveMap(\"TNSLight613dry.Map.Gbx\");\n        yield;\n        wait(IsEditorReadyForRequest);\n        for (I,1,30) { yield; }\n        QuickQuit();\n    }\n}\n";}
string ShadePath(string file){return IO::FromUserGameFolder("Maps/"+file);}
string ShadeName(uint n){return (RoadTrack(n)?"TNSLight620-":"TNSLight613-")+Digits(n)+".Map.Gbx";}
string ShadeStamp(uint n){return IO::FromStorageFolder((RoadTrack(n)?"lit620-":"lit613-")+Digits(n)+".txt");}
string ShadeWorkerPath(){return IO::FromUserGameFolder("Scripts/EditorPlugins/TNSLight613.Script.txt");}
string ShadeHash(string p){
    if(!IO::FileExists(p))return "";
    uint size=uint(IO::FileSize(p));
    if(size<100 || size>16000000)return "";
    return Fingerprint(ReadPart(p,0,size),size);
}
bool ShadeDone(uint n){
    string proof=ReadText(ShadeStamp(n));
    return proof.Length==64 && ShadeHash(ShadePath(ShadeName(n)))==proof;
}
string ShadeRoute(string file,string uid){
    if(useShadows && selected>0 && selected<=shadeJobs.Length && shadeJobs[selected-1].uid==uid &&
       file==OfficialFile(selected) && ShadeDone(selected)){
        print("Verified lighting "+ShadeName(selected));return ShadeName(selected);
    }
    return file;
}
void ShadeRestore(){
    RestoreRoads();RoadMapChanged("");
    for(uint i=0;i<4;i++){
        if(shadeBefore[i] !is null && shadeHosts[i].VariantBaseAir is shadeDonors[i].VariantBaseAir)
            @shadeHosts[i].VariantBaseAir=shadeBefore[i];
        @shadeHosts[i]=null;@shadeDonors[i]=null;@shadeBefore[i]=null;
    }
}
void ShadeSwap(){
    for(uint i=0;i<4;i++){
        auto h=shadeHosts[i];if(h is null)continue;
        if(i==3)@shadeDonors[i]=LoadSlope044("CanyonCE/Media/TNS044/");
        else{
            string id=string(h.IdName);
            @shadeDonors[i]=MagnetFile("Lagoon/Media/TNSMagnet/"+id+".EDClassic.Gbx",id);
        }
        auto d=shadeDonors[i];
        if(d is null || d is h || h.EdWaypointType!=d.EdWaypointType)throw("Missing corrected variant");
        if(i==3){
            if(!SlopeLayout044(h.VariantBaseAir,false)||!SlopeLayout044(d.VariantBaseAir,true))throw("044 layout");
        }else if(!MagnetLayout(h.VariantBaseAir,i,false)||!MagnetLayout(d.VariantBaseAir,i,true))throw("Loop layout");
        @shadeBefore[i]=h.VariantBaseAir;
        @h.VariantBaseAir=d.VariantBaseAir;
    }
}
void ShadeEditor(CGameManiaPlanet@ app,ShadeJob@ j,bool warm,bool high=false){
    string file=warm?"TNSLight613warm.Map.Gbx":(high?"TNSLight613high.Map.Gbx":"TNSLight613check.Map.Gbx");
    if(!Ready(app) || app.Editor !is null || !InTurbo(app))throw("Title changed");
    app.ManiaTitleControlScriptAPI.EditMap(file,"TNSLight613.Script.txt","TNS613");
    uint start=Time::Now;bool seen=false;
    while(Time::Now-start<900000){
        sleep(50);
        if(!InTurbo(app) || app.CurrentPlayground !is null)throw("Editor interrupted");
        if(app.Editor is null){
            if(seen && Ready(app)){sleep(300);return;}
            if(!seen && Time::Now-start>60000)throw("Editor did not start");
            continue;
        }
        if(seen || app.Operation_InProgress || app.RootMap is null || app.RootMap.MapInfo is null || app.RootMap.Blocks.Length==0)continue;
        auto map=app.RootMap;
        auto f=GetFidFromNod(map);
        if(map.MapInfo.MapUid!=j.uid || f is null || string(f.FileName)!=file)throw("Unexpected editor map");
        CheckRoadEditor(map,j.uid,warm);
        if(j.special){
            array<uint> count(4);
            for(uint i=0;i<map.Blocks.Length;i++){
                auto b=map.Blocks[i];if(b is null || b.BlockInfo is null)continue;
                int k=CopySlot(string(b.BlockInfo.IdName));if(k<0 || k>=4 || j.hits[k]==0)continue;
                if(b.IsGround || b.BlockInfoVariantIndex!=0)throw("Unexpected variant");
                if(warm)@shadeHosts[k]=b.BlockInfo;
                else if(b.BlockInfo !is shadeHosts[k] || b.BlockInfo.VariantBaseAir !is shadeDonors[k].VariantBaseAir ||
                    b.BlockUnitsE.Length!=shadeDonors[k].VariantBaseAir.BlockUnitInfos.Length)throw("Editor geometry mismatch");
                count[k]++;
            }
            for(uint i=0;i<4;i++)if(count[i]!=j.hits[i])throw("Placement count mismatch");
        }
        print("Shadow geometry checked "+j.uid+" warm="+warm);seen=true;
    }
    throw("Editor timeout");
}
void ShadeWrite(string path,MemoryBuffer@ buf){
    if(IO::FileExists(path))throw("Existing file "+path);
    buf.Seek(0);IO::File output(path,IO::FileMode::Write);output.Write(buf);output.Close();buf.Seek(0);
}
void ShadeText(string path,string text){
    if(IO::FileExists(path))throw("Existing receipt or worker");
    IO::File f(path,IO::FileMode::Write);f.Write(text);f.Close();
}
string ShadeOriginal(CGameManiaPlanet@ app,uint n){
    ShadeJob@ j=shadeJobs[n-1];
    string source=OfficialFile(n);
    auto c=app.MenuManager.MenuCustom_CurrentManiaApp.DataFileMgr.Campaign_Get(title);
    auto m=OriginalInfo(c,n);
    if(m is null || m.MapUid!=j.uid || !m.IsPlayable)throw("Map unavailable");
    string root=IO::FromDataFolder("Extract/"+photoRoot);
    string p=FindExisting(root,source);
    if(p==""){
        auto f=ResolvePhoto(m,source);
        if(f is null || !Fids::Extract(f,false))throw("Export failed");
        p=FindExisting(root,source);
    }
    if(p=="" || !Sized(p,j.size) || ShadeHash(p)!=j.hash)throw("Export mismatch");
    return p;
}
void ShadeOne(CGameManiaPlanet@ app,uint n){
    ShadeJob@ j=shadeJobs[n-1];
    string target=ShadePath(ShadeName(n)),source=OfficialFile(n);
    if(IO::FileExists(target)||IO::FileExists(ShadeStamp(n)))throw("Unverified existing output");
    string p=ShadeOriginal(app,n);
    string a=ShadePath("TNSLight613warm.Map.Gbx"),b=ShadePath("TNSLight613check.Map.Gbx"),d=ShadePath("TNSLight613dry.Map.Gbx");
    string hi=ShadePath("TNSLight613high.Map.Gbx");
    if(IO::FileExists(a)||IO::FileExists(b)||IO::FileExists(d)||IO::FileExists(hi))throw("Existing shadow work files");
    TnsLight original;original.load(p,4);
    if(shadeStop)return;
    if(j.special || RoadTrack(n)){
        ShadeWrite(a,ReadPart(p,0,j.size));
        ShadeEditor(app,j,true);
        if(ShadeHash(a)!=j.hash)throw("Warm file changed");
        IO::Delete(a);
        if(j.special)ShadeSwap();
        if(RoadTrack(n)){
            BeginRoads(j.uid);
            if(roadUid!=j.uid)throw("Run Install / Resume to get the Turbo roads.");
        }
    }
    ShadeWrite(b,ReadPart(p,0,j.size));
    ShadeEditor(app,j,false);
    if(ShadeHash(b)!=j.hash)throw("Source copy changed");
    IO::Delete(b);
    string dh=ShadeHash(d);
    if(dh=="")throw("No saved lightmap");
    TnsLight@ light=TnsLight();
    light.load(d,8);
    if(light.word(light.first+20)==0){
        print("Cache-only save on "+Digits(n)+", retrying High");
        if(ShadeHash(d)!=dh)throw("Changed temporary map");
        IO::Delete(d);
        if(shadeStop)return;
        ShadeWrite(hi,ReadPart(p,0,j.size));
        ShadeEditor(app,j,false,true);
        if(ShadeHash(hi)!=j.hash)throw("High input changed");
        IO::Delete(hi);
        dh=ShadeHash(d);
        if(dh=="")throw("No High output");
        @light=TnsLight();light.load(d,8);
    }
    ShadeRestore();
    if(light.word(light.first+20)==0){
        if(ShadeHash(d)==dh)IO::Delete(d);
        throw("Cache-only save");
    }
    auto output=original.merge(light);
    string digest=Fingerprint(output,output.GetSize());
    ShadeWrite(target,output);
    if(digest.Length!=64 || ShadeHash(target)!=digest)throw("Output mismatch");
    ShadeText(ShadeStamp(n),digest);
    if(ShadeHash(d)==dh)IO::Delete(d);
    print("Lighting ready "+Digits(n));
}
void ShadeRun(){
    try{
        auto app=cast<CGameManiaPlanet>(GetApp());
        string worker=ShadeWorkerPath();
        if(!IO::FileExists(worker))ShadeText(worker,ShadeScript());
        if(ReadText(worker)!=ShadeScript())throw("Editor worker conflict");
        uint failures=0;
        for(uint n=shadeFrom;n<=shadeTo && !shadeStop;n++){
            shadeStatus="Track "+Digits(n);
            if(!Ready(app)||!InTurbo(app)||app.Editor !is null)throw("Title not ready");
            if(n==163){
                if(shadeFrom==shadeTo)throw("163 uses original lighting. MP4 editor incompatible.");
                failures++;continue;
            }
            try{if(!ShadeDone(n))ShadeOne(app,n);}
            catch{
                string reason=getExceptionInfo();print("Skipped "+Digits(n)+" "+reason);
                ShadeRestore();failures++;
                if(app.Editor !is null || !Ready(app) || IO::FileExists(ShadePath("TNSLight613dry.Map.Gbx")) ||
                    IO::FileExists(ShadePath("TNSLight613warm.Map.Gbx")) || IO::FileExists(ShadePath("TNSLight613check.Map.Gbx")) ||
                    IO::FileExists(ShadePath("TNSLight613high.Map.Gbx")) || failures>=3 || shadeFrom==shadeTo)throw(reason);
            }
            yield();
        }
        shadeStatus=shadeStop?"Stopped":"Through "+Digits(shadeTo)+" | skipped "+failures;
    }catch{shadeStatus+=" • "+getExceptionInfo();}
    ShadeRestore();
    if(ReadText(ShadeWorkerPath())==ShadeScript())IO::Delete(ShadeWorkerPath());
    print("Shadow queue "+shadeStatus);shading=false;boardDirty=true;
}
void ShadeMenu(){
    if(!UI::BeginMenu("Turbo | Local shadows"))return;
    if(shadeStatus!="")UI::Text(shadeStatus);
    if(useTurboMagnets && useOriginalSlope044 && lagoonReady && useLagoon && pending=="" && shadeJobs.Length==200){
        DownloadMenu();
        bool single=UI::MenuItem("Bake selected track "+Digits(selected));
        if(single || UI::MenuItem("Bake missing tracks 001-200")){
            shadeFrom=single?selected:1;shadeTo=single?selected:200;
            shading=true;shadeStop=false;board.IsVisible=false;startnew(ShadeRun);
        }
    }else UI::Text("Enable MP4 Solo mode and Turbo geometry");
    UI::EndMenu();
}

// Download only lighting by track number. Never upload profile data or map bytes.
[Setting name="Lighting directory (HTTPS, blank disables downloads)"]
string lightHost="https://github.com/ydooWoody/TurboDeloaded/releases/download/lighting-v1/";
[Setting name="Fetch missing lighting when I play (from configured directory)"]
bool fetchOnPlay=true;
bool fetchingTrack=false;
uint fetchedTrack=0;
void FetchForPlay(){
    uint n=fetchedTrack;
    try{
        auto app=cast<CGameManiaPlanet>(GetApp());
        if(Ready(app) && InTurbo(app) && !ShadeDone(n)){
            shadeStop=false;
            FetchLight(app,n,LightBase());
        }
    }catch{print("Using original lighting for "+Digits(n)+" | "+getExceptionInfo());}
    fetchingTrack=false;
}
bool AwaitLight(){
    if(fetchingTrack)return true;
    if(!boardPlay || !useShadows || !fetchOnPlay || !useLagoon || !lagoonReady || selected<1 || selected>200 ||
       LightBase()=="" || lightBytes[selected]==0 || pending!=OfficialFile(selected))return false;
    if(fetchedTrack==selected){fetchedTrack=0;return false;}
    fetchedTrack=selected;fetchingTrack=true;startnew(FetchForPlay);return true;
}
array<uint> lightBytes(201);
array<string> lightPin(201),mapPin(201);
void RegisterLight(uint n,uint size,string pin,string result){
    lightBytes[n]=size;lightPin[n]=pin;mapPin[n]=result;
}
void InitLights(){
        RegisterLight(1,795503,"c3217b17af898d5bae83dc9471c09a4d6951670a68e4b469025d9d376b0d4ccc","4861bde6c3624c63c284ef974d4b28fbab81ea712d18ef92a35ff55475ee7804");
    RegisterLight(2,779713,"0f1938b449cc7692dfc6a981e82b3520af44617ca813cb750830d7ae85510cf7","7136091318f28363abe8eeae2b4783ed475e01682165975fff895ebfb4c52683");
    RegisterLight(3,810372,"52f2d8d9571a0cd36c33f960fc76a95223515b269c4c7945f20425f869ef7056","d1ee6ec0350cd6df24958a2c9e1498057032c90e2aad00b5d6216c0bb46c5d0f");
    RegisterLight(4,760724,"fe6978e8d3b139dbaaad13dfc3171aaeb1a4408d3a0b940547051a5294bf822e","d72f296c40b443ad39452ede4385cc4b841de2e59b9a1a47e9047805f94a78b0");
    RegisterLight(5,722925,"997ca6aea9e46b430a44aedea777738335a187c7b67e7e505d367b0ef911b0ae","30e50dc628373d4bd0f8125c0c4761ee4623a4b54d3a19627b1807ff1ce64d70");
    RegisterLight(6,812587,"66d850f347c2adbfe1cef524b9ad9d0beeaefa01de425b9e5645f3ea826abe42","2988368464b3bfc5e0ed9a82276fa7975dce72e3e41eb19e03fb52055db6bc9d");
    RegisterLight(7,753670,"777379f72a00c0594d217bcc22260aa9062ebd75dafb76c5f5b891f2563c4fee","a1db774b5404c16fdf604d44669e0121622888bf9c5293247bf5d336a3870dba");
    RegisterLight(8,839525,"a0a3242756cc5f4d75a31cfd1762c9ef56ecb8dee959cadabe34d6bfa03aa48e","cbab95898c6751ecdf982977c4cceb5071054d85f92bcf5099eca5a91e2be215");
    RegisterLight(9,800107,"25ec13b6190470503dc04794db6cecc52e98ea2be44010532f5f78f851c87ae8","9b9ab74e7203e76225d17d4bdcab6af63ff5f887a12de33225c13bae4f5bd873");
    RegisterLight(10,812821,"a4ec748060d1bfeb4810648ded8cc3f706f651f003d158b383d45f382b63091a","c1fbadffb52777db7f7a448769eff8c8501895b5cb34e337a21470924f719662");
    RegisterLight(11,973565,"8c2acc58eb484fd8f6e721630c74b5912f76866b242d92d2cf80e3620547599e","180862e63a0bbe7e80a26b30b7e5f579c7f90663de38d9f22b5ce4c04e00b064");
    RegisterLight(12,970229,"62fc8c6d87186a3edb41bbc8af1f29271207a51c0f911c9a2e85ffb986aa9d83","63b80d6c4db533ba0bf72dc7ae30d2392e73c010e8d4cb5670dd115a67c70ff7");
    RegisterLight(13,948293,"7d242b38329a6566209d74dc58bd18e2fa7e6ebf3c539b58db9a2e51f5aadef4","7c7aa129f62aa0b0ecc38068ed61b2ebf36e032476598473d546236e8ec09b7c");
    RegisterLight(14,822357,"292ab59b7d628a3a8a47b5512670735de1dbf5bb8bd110f15cdb59c74e1ae23d","d2d1fa04713f1eb8e9a56bf09d8d3251b4a444f99367133827e6d47672d5223a");
    RegisterLight(15,835738,"7a581cb062f023c9fbe2baad75bbef47af061d30c75319c62a12bef4977f7123","02addf114c2ca77cbb1df1c3659751fda6d7504cbe6c1f18d50fe02d10e14b26");
    RegisterLight(16,837494,"a208785e6f8de17d70834294b9f07d2f80e3e28e0ad12d44ceaf795ff91ea516","fabe65e9beab8f84fbe000cea356564187d327dacd545ad0abf89304e4e7fa38");
    RegisterLight(17,923584,"fe7f55823e92b24c833a149110158bde484a296d2e31e75e8ff76ceef01a9e6a","36753c8175ba0c02f0da371b7c0b79fe782f53ee60895cbaa60ca646f83079da");
    RegisterLight(18,909585,"3c3159f8d911f9c40e0f4d2171abdc67408dbc466a8d8bc8c91419e92df1375d","06db933b78e64ab9814a6dfc699fbe552bd9bb58c45260d1241ffd6db1b18905");
    RegisterLight(19,967219,"523b8634c53e574e9fb769e555cce0301b46ebbc9961ea02a0c1404e26af92ee","c317c65a5f1d79349a3e1b8bb44884eafd5191c99c1deae68f2c2317c7692e29");
    RegisterLight(20,817707,"0747ba93b11ce1866be268d2420a825f7ee5b6fca14803f3d684ef76075ab945","36329479652f7e24759654b900dfc7c61b29c3632a869584df5ba223cf25ca86");
    RegisterLight(21,713642,"8abd042297200989365bbb8e48d403985a343694721350f7f2017434216e588e","14da230dab8bf9eeaea63e854cc8ba73c29f55b445bc7afd6065f8bc8bf32296");
    RegisterLight(22,867771,"ce508365ecf0a9aef66e959f791f904bdd498040911987cdab8935548d38718f","d31c0d8b25c44cf36754d120ba2b14b91261abc9231370c926abde21eeddb589");
    RegisterLight(23,715169,"52bace90e62d4b361262d990383ff1eba842e421e9865fc5a6a7453db43875a1","8cfe5288543b2daae2904fb8f8e9a3d674e577d4835a4afe38b5659cc41404cb");
    RegisterLight(24,677010,"1ca2270594fee49558fcc0220112c0b81fb5f2522213a4c25e297385a7ad698b","eb2b45d8c805437e165829ee3946e004c0c3b589207588e31e332ba981fde526");
    RegisterLight(25,809051,"9bf50476b7174dda036ceaf0fa1dbf1a0c1b01b27c60d757f2414a48b891dc4f","fe3154d2b137a70661ebc35b17c2b37694afb7c4a28632ef86ab1827934983c8");
    RegisterLight(26,731569,"b077b3357e7e52d19124e60d150a03a8c206888075437ac44bec91c5a7d8f856","91826034c16db4196422fb9bb3ea4058c980bfd71c483be28db7668d0f70f95a");
    RegisterLight(27,821539,"93403af857ac53d2c12ebf8a0a74c6f96d0b4240ee474c7dfb30c91e68d31da2","a994d58727f3946e535cd20dab2333ef02e2e497df8feb17215c836792443c77");
    RegisterLight(28,830987,"19ea933027db77d1b52407d0a2557924485dd868e2633cb1d88bc4df6ace248c","7723098d03b78430ff2071ee661def4c6ec79855220a359273c5351a80c7df8f");
    RegisterLight(29,772389,"767d3ec7fc0a34a1c2ffba487bac6d709ac14bd6cf039452a6d73d57a112e034","9a22dabbe63db1c16f91e121e66a9aa48461cab1aac4e73b62aaf21a50ab51aa");
    RegisterLight(30,707745,"22617eda7661bdadb332f3eeb90a262acef0055dc1e9726884b4f50df6f82eef","d7e3aebb372fdd162f62208b0425d304f620d29134f9f2e247d5bdee0f5fc1d0");
    RegisterLight(31,738904,"aa3ede768a90d97cf05b0371519a9cc1bc8e16e444cfc9f31e3d31fb0711858a","e3ca6d264f6369ce73b36745d5ad1c2ec7eb2777288db05ceeb69fa85785fa67");
    RegisterLight(32,704098,"4828df3f30588219ae1d12a3b3605cb2c599f42d91dbd13ca9e437d21c1fe94e","6316f846e26a77f2bd3958cab268dbf63b3714415883b313ad668b94abaf8408");
    RegisterLight(33,724623,"051da5894a254f370ef7710f596793853f24387627c20c77c0da02d73b054f24","c4da5ce29c4a8c4d3b5ca01819f156d7a6beef0a3934651d61a76499711281c2");
    RegisterLight(34,690275,"67f5a301dc52b5c337867371c18fc5d2b000b3d43d3d40b5f75ffc29197bc8c8","027fa50cc92314d0e40dbba3564e58442e1b143bc25885b53f18a4ea29fd4dc8");
    RegisterLight(35,707178,"9a9dff97fc64ddcc47568724e92948a2808848409b980f9714e9ffd8a7190157","ceab696025f37a1204f18ea593c026f85c43e1e74505c7033e2c1e51dd61b2ad");
    RegisterLight(36,713919,"77752d6d82ee76cf83ba636c5dd12e947849db884910f569de4e48ea64898a53","d539993674f4fbdee22da3273ffc881158e09f3cefd1888b94c335f813bff588");
    RegisterLight(37,656886,"c1c1abdbd7a4678998914887c02405aeb9c6c853caa9c8c9de6f7cc0d1185da9","999338da6b0dabc32ebbbb22c3ec0449ee0df1d1562741b2eb627ece23a6b27f");
    RegisterLight(38,860578,"71def3ebfbd9e0525ad7901dcd9f74cc22782ee19f62004debeb2609b8b03e1f","f738c8736f1ad14adf5843462e8db24c02df446e0821efe2cc9f7db9bb88c5d1");
    RegisterLight(39,716842,"a105f1967402655faabda70f85644d67a2b51a5c4e98d2002e8291cd59f63676","2822449fcbdaa148d2931ca67391d0d5ae6730a3433b86cbcb41c3205830392d");
    RegisterLight(40,747229,"03ed05990bfc8c13909310f863dfad64fc81f61127174de3cf670e56be471bc4","d4ecb1d28940c82e716f9805a902d21406ce4978d977582ace80696c04d6936b");
    RegisterLight(41,786604,"b110d3522b39cfebc3350373f4e1648925f8fb68e5b1268c9069e1acc1d26e83","6307445754645e9e83b0070fbd72cb86fa2ec37b9be5c7cbdefb476b4a42a46f");
    RegisterLight(42,818783,"c58e8fed2d00b968cb7b9243a09708ebee62832b9499c796eb58b059583c5ef6","8446a7f526a1500e7442204d9fa44229dc9faaed3effb64cec4a4b94fecdd7c0");
    RegisterLight(43,722383,"7544e93055e6a4280ba6af3eef06419f72e149ad302ed63bad16b8a0bad1040f","38209e1be2a7f5603ac4c9584e40e8a7cf9b068279573ad8decee2341d010c61");
    RegisterLight(44,823329,"422a891bb622bcf2ca8e4b30c3bec1b5f4a78367dee4a4e985afa4c31c1d1391","d05a46b0f9b31122b3cc76bdc10333f5c0f3fde41c5d2d790d295ec33de5f4eb");
    RegisterLight(45,748879,"56791ff186422cb46e50144cb57557a03732e384a75c542861608d4f0ded7d4a","edfd79ad2db7eda464d28669726b65663b0078270128bec5202cefa3137da166");
    RegisterLight(46,847504,"0dcdaed027ecf3c1549a6a91c5ad57193748ecb7516c8134834a8567b8c39470","3608ebdd22f9c760a721f54e0cde802b47d0f3f7f311ee7a079d162b94accced");
    RegisterLight(47,893184,"4ea011f3de8f07a6fbd68578852d8151bf507a4d954ee128bb79a2919a40c58e","2bfe80c4e6e72524adc4bdf296f0c150824cf95ef59204ad91348c99a6f09bc7");
    RegisterLight(48,978449,"4949ba36f50144c15afd9b450f4c29868c1f9a761f948b68fbd2ecfd74d6498a","35e143fe3a3ce3fe0957f64f11ec74b56ba669a2b25b9dd4e9c85535b0808872");
    RegisterLight(49,779203,"170f7557345d4c165b342e6e0c98be82089f0123bd91c3e8ea884f2338ea9c64","a6b9b2d3fb2b95724d005118de775d456edea063b2abe79cca09363b96380beb");
    RegisterLight(50,830064,"83653ba59e8547a1a48210f44210fef6048b2daa5be205c28acadd06698d628d","24996b098e882757b08498e6261384b8b6c945107943e5854b06c9701e3df60d");
    RegisterLight(51,941195,"44ba0a8ec0c336aabf17b033636b88b114d04c4d1ed91a4117b61c459b24754f","0ac33099d7eb6778d233d4595bcdead8a7b85da6910d8f8029da99e0935ffdae");
    RegisterLight(52,921852,"b30aa69a504d482b72b4a2c817e3bf6c62af127fd5271cca42d64f6c9ab30e89","2ec102bd191c0d44889d8d0c31a433ac6b779c89e1cf5b2f9c35c1df38d1be29");
    RegisterLight(53,987155,"412bb3394915dd90b859e1fc77b83492cad34c260c9444bd9ec239361869caea","8c01a8df77559cd488b03ce4d734f514c51b3558b21e480e0ab750f63da6e18e");
    RegisterLight(54,917399,"75dbcfd4345ad59520a3735bf745b19e12abad7cf76d77f95cc8c510ca2d4a8a","14f078f8b07a6abce716503c2da2d4c6dc0c83cc54653738c6ac4f376b801475");
    RegisterLight(55,880127,"4034c492e51dd3195a6b53ebbb9876072c1109c5c975825233a573ef8c4cb709","d23b09187ddd4575ac42544a4298ec34499690cd86eaa546f6cefb2abd9f80f7");
    RegisterLight(56,923223,"de519a117572637a8a761f913727c79ee4643ae52bb39bf0d23a45aff446531c","11e4f716f023f61568f3fce26649516dca335d776b36e690bafca758f5596e49");
    RegisterLight(57,876165,"e4f11c08535742b61e5a7800886a28cdce0551aca570fd165488d48c73b7cf35","e755fdb014634756cd11d90467efe3370e644106da93c9fcb2947ff0a886ce13");
    RegisterLight(58,847171,"2ae7cffb5c4d4cc0aeb122fee51d7f0b81102bd6def21846cbc1726935f8af4d","7d10eed64426b2759aae42e4d6983b57ed98a2e8ea21c0b78c60370a0a86961c");
    RegisterLight(59,907046,"74eeacf21e0ffcb6ca38dcc492274fbd8183b737eb1f5e0b7f1785174fa77c62","ec12dcf51bc1fe2b77d2754f26945eb6e22089891836d2f086a09e042fce156b");
    RegisterLight(60,821156,"a0bd417e26b7459a53c6e71f6bae2908fe5b0b69879ecba2bd7b119888b7603c","a77402825c95c4e6ee4758477634c6417090929f666faa7eb1f8e13e604af9f6");
    RegisterLight(61,724926,"dc06f969109946d76df9a9f67a7825fb9b17f35d0d72a20c6122457a3079b677","e88967ea4781deb927125396206ee7d61f6d450a44232929bd3664fac510b89f");
    RegisterLight(62,736354,"fb3e05e2d5eee457a0df0ab33ab05e5d8bf13777ce79ad02625be2a7cb08746a","4f57ea71528c1e2700a8047c30f51679a581bfeb441c36102337c44a0c5f914d");
    RegisterLight(63,798869,"f645a433c93c719dd7334ca88d5b8066e985f64f36ef4634855310f55c1b62a2","3f257a2cc5feda0a6ba71fafb702ceec0679bf3195978977e58233c8091a5c80");
    RegisterLight(64,867679,"04a87e940a8dc087bfd603d3285261ee8e352f83477c1ed52ecb27eb90ebfac0","019643dcc4dd0e60ebbf038155d437bf73c577062d801a46910436210acff1ec");
    RegisterLight(65,682351,"c744fe9899b849e896092881b667accc4751936d29783b260a7fe013b7bccc25","83f35df9de5bff532034726b9a43c0c8ab86cb619eb80c42cee125a28dad53ba");
    RegisterLight(66,740404,"99c679388941c2ca3fd2a4a3372784e53920af6079b8e02113525076ecfe7432","4837bb245d1b10f349bad904becce8521bb7da85f9dbda145b7e7a85717224a1");
    RegisterLight(67,772224,"f2f30682b7e9c3aad88bff45a7ffb7b2a11b03a0fe6d2fc96853a22a02792db7","15ef6efabfa8d992272cd47b72a6619a0f390287f5cc82fcbbf14a4b45730116");
    RegisterLight(68,649542,"fcbc784d8210a9ad0d7c9f1987f64986dc7e36c64761445747fff1a63e6cf4fe","f69c8af8dbc50c79d391d234f4f09ad7c1b597676d44d82b821b52febbf05473");
    RegisterLight(69,761368,"d1d6bc15a4bde25d3cf05fb159d246e325b31fee074b15f3a7a72486c7e212c4","ac295e824f6f0b15948546fb24ee4f89411400c0414ee4230f056a20e5e5e10b");
    RegisterLight(70,719279,"12c620296604d8408d819171abdff9c0d4367f5fb65d7098a242ec178fc2feaf","b85d343c354ff486c634dbe04e628fce381031a0e284ac54c822d8a320afd1f4");
    RegisterLight(71,767799,"f9a628ceaf196e552730fe353891b692ce20b92257bde87384161ac853c20bdf","c7073003c4601ee037dd7f288ebb113a1c5954b33e0b0c83a6ad6a61a13befe1");
    RegisterLight(72,665730,"317ebcdeb3748e129c149273dc6a0f3b95cc97e1fadc4bb56660bf6eb644f27e","1e104a2cc736a9c66e86cdd3ec5e608757c65e1b44b19c0f235d306929d7695e");
    RegisterLight(73,1153096,"c991698f2e5ae1205532c393fd3bf4783af30e67c6f122e7b6f531693c9975c6","d677d86359e6afe9894e1e4f5fe5598baf121923ed78c3a1c5e44273bbbb974a");
    RegisterLight(74,794870,"ea24b5c1fd642c744f37558b691d4eb48bac3f94e5ae59a0bce510d39de365a0","f114bb04f2d251a3fa396ba537252e74772877951f8f9b61f6fa0173025fc79f");
    RegisterLight(75,645951,"ac195e5606c6145e645e25f338413d88d8114fbe2f76f6b32290c1816c1c8240","3c44d36442fb1ae80b7b4bc28b494b0634c40a34713526a7a54e02f4d9a062b8");
    RegisterLight(76,785526,"af7edd367ca8a80f97f4867db97f7c55edb1eb4d0413c1551e9fea3f35815333","5d02490104890896c4ca146b5fc79de23bf93ffe52615c2a29209a6dd7822d2a");
    RegisterLight(77,960663,"e97ee25773acd95e6536d69b945919aab6dc171704d76f9eb0e38b819e34d622","696f0cfc1f005f1d58c0e8390c3283cc4e8a40767772cdeae27e95f182bf0b03");
    RegisterLight(78,998408,"4794119c424161b78f717cae01878c3b2a1a1e5ef5ed6553aad589204621b396","7e561083b1c4f2ee006723e146cb2e80ef841d080b8458838d9fb91114a0fe7b");
    RegisterLight(79,704630,"fb8431e6b52619ee6374b8451bcf23c36c0c62b3092294d7cbbdb6cee9f7b837","3b1718196eee019fe30f45f671609a6cf49bc7f401c9d74a9b4a13af85ac3206");
    RegisterLight(80,707747,"bb5a2ff8cf11d9a3eb9b3a9fc8993f22a436164ec0435e9286244362eb974398","a7fa6c58d1a22e53a92d366864abf55a5f748df712c58f44b9dd2f77b8d8e6b7");
    RegisterLight(81,844585,"6afac4ca4b07128d50540a3d0f09852bf479bba41c6665528d1b758d0624d0b5","27acef855b707dc6deab18a7b2eb17ece33fa9445ae642347932b41b60d9a7b5");
    RegisterLight(82,962615,"8d2cb5c153043703c4f686bbfa82002c1b1391c91a26a3e97105b26c82ab70e9","3649afb98cab147131361e8288d367d4f3478ef56e2c82e3cf2574207eeb1ff1");
    RegisterLight(83,935531,"b61e33cb79acfbbacf0b64d9a128e7a2722058f970b644cf9b82f058b78851d9","50103fa98585d2c0a5095dfec314743a75495fd7965f7817af246781fe5353e3");
    RegisterLight(84,844859,"1c17c69ccc209d4bcbf5f30d81a53eea2a349e695ae4614194175d299a1f7e29","7bca63962331b134bb2cd8f6b8853ddb1814421f4327f9743f006254c79aa143");
    RegisterLight(85,922291,"fd6ef71aae74114d13f9a22d2544a7fdaad5527d6b86933ad4972877cc6cf08d","98671e11992d859c10663b8e4abf190008809d4a237ce1ea2000bc9eed891e00");
    RegisterLight(86,730563,"08761448b8b43b455d4b1154e9b13c56ad64d3d6639fa0157fd104163fc9aa0b","ad9c8843e1ac5a11727f5b83ac4c1e4c1bcd2ca6e871460cba1d1a24bb9dca6e");
    RegisterLight(87,913885,"8416019f33cee411c99aa667f186565664cea49373d81f91caf49597216583ca","c9c8597fa3188088eb5f363b95cfc07e81f8fe12f2392dcecb20d0ded856ad78");
    RegisterLight(88,906635,"41b46e1242f6e8e140d5c72901f30d06c4aedcfb576a18090b910a7d92d84a95","59c10d660a9e23303fdcf33486e47565c4c135407f54868b3a850c075e00f3d3");
    RegisterLight(89,695302,"fc2f71a61b3dffca8681d78c959071ea556cae00df14c03b7c2277af82553eb1","d145860957a3c1dc7667089f4f73692de677bca7b7af740a491f0e2c4d64bfcb");
    RegisterLight(90,938422,"4d9e29bb90d7f2d751d1b4d5611e3b79051ef7bc11947770774e3ca49a52c57e","316a14fb68003193a72418f8c1332cf45e52f2527490b1a5109a3d60a59196be");
    RegisterLight(91,919450,"a96a1d97b468ba3b737935f144adc06381af636669cb7dc2b90acc0e7d93838d","e2aa05043ae0f0afd58b4f5c1be5d7eccd4da945a1c713c14f3c6232ff19b6c7");
    RegisterLight(92,886524,"08b73bc530bbc225d98df6b1ad1060681429222875444ca27cf3d2bfc74c8be1","c2c1a718c8c88f239e1337119725efbf89d100b8e70cff11c906e8558c4e3f26");
    RegisterLight(93,825221,"5c169809cd0523ad9a912e511ef35cea8df699f643760467b42bece78fc1c579","238b03846ef99ae5accfffbd26d68daf7958ee35c4b6ff94ff911846fa52cd91");
    RegisterLight(94,887410,"9673601b5aed1e228be57e374fb087ed5a4cc33362f8b6fc1a7aebecc14e8148","afd807bda9ae4b44bd6429ef00b1f0d9337637f56df74ee3f75fe69ce9f236c2");
    RegisterLight(95,884134,"a9e808dc6f1cd84d5471d551fa71c550bd0f0bdebd3ee8cb8e4a6ec2be39063c","8dad2baa691d96fbc20222ed3631cec40f9c4d902f9db81a2c11c740e6853b5c");
    RegisterLight(96,897404,"c1bb5d9dc7a7c1cd1d8cca86776ae9e9c0f15a1041aac39bc12074df8c434795","f5c2fdd86471eaf5fb6e7593262b427ec52f24e93dffe028aa803ac818e98109");
    RegisterLight(97,887877,"db8a746fd87a110301f057e6ef3494184f6e36e536999d4af5195144da315f65","e4bc282f0e31ac1ce5a8ecc6e2361f9712911461593f29ab9bcf7b809bf848ab");
    RegisterLight(98,966549,"c4fdc71070b0a77b69d8d8bf31a0854578c054803a6cf190095ea87fd9a906ba","195ce9622d00582c09ea54a249e33c0b1292bc15c387be0b28b40f9c9909f31e");
    RegisterLight(99,963124,"6a3c45692641e06201f393642c39b7f67418a6fb9d0ab79c023bc11a7f87402d","844638b058fd4a322b0a3f200c70afe1c00d18a62b16eda2572cdc6a797bf283");
    RegisterLight(100,949757,"ddabc7385db8011a485018a1ec308275f7491ecc085e96c4475ef48616df8886","f5bcb16717bdca30b096416d8410bcb417f131a3b94f8d35bead6d62d9e6612e");
    RegisterLight(101,818755,"5f21322f68f01c84016ff795d66d952e3dd7502403f6f6abc858b6b1941a0b36","3627feaf67fab3b8a9ff637562641b7bf541e3525a0329df4f65962378c8a9b8");
    RegisterLight(102,800887,"28767357c6dfec41c0dc8901449850427ab1ae6a61df3f4acd4cafa3cb505783","bfb99d3cef5714aa4cd1f35464d4f8a51e7b17c3a8fb7be97af55be9737fc713");
    RegisterLight(103,811361,"65012d2093cad54f29437a3a54726e52cda45cefaed31e12c9a4ae00513cf82e","6a1c08e73a8c5f794c55e59b7ba79d14533e0cfed21791b69a6916e356aa297f");
    RegisterLight(104,635393,"2988478831f7eeda5a4a9e4416dac55bb472b95c9b87172c126cb48ee81a9b9f","575de3a283a80c34c1d203543325e912add1f51aa36d84589f6518c94c3d7843");
    RegisterLight(105,740649,"d8732eeb3b1da4850bd766cf291cae83e3b8f6989e0cbc01aeb720c9c145833f","c0030b342a78a5ec39a9ae1b51add827c752e46ee86a8f3e29fb5572afce04a3");
    RegisterLight(106,702899,"2c827f38053459920a62e9a94d6d25726dc705e308a75ff42b76eebca8d9b79c","99fceea98f7ab8da46edef7825e5d302ca5efc5fae32e31c8c49609d077961be");
    RegisterLight(107,778912,"3ae96151c01fd04dbc458c45ea18ebdb23ad7ea7dda06e1841aefd6a5f126ecb","87337f6915ba08b5f2a96f68429902602d3c06642805ddcb84739fb8256ee1c2");
    RegisterLight(108,808695,"7ef7590437783a6a8938acece86d358a69b974d641ae03578328f341ef05ec87","fa15267f8fca49ea49132348b1d111517631f9600164ecbabee5cdd0a764d444");
    RegisterLight(109,738711,"d5ba030c30dc255a7d9fe722ae4ddfe8451e3eb01cbed54a53647a708d91e3f5","9f9c0cd9f5e655950da0803dfb0cbb8a93d4a50fa84a84c906906ab40a802331");
    RegisterLight(110,753939,"44aa83285b3729f8ea009c5bf655eabecd23d5c364f66e1561a7dcb7ca3ef1a9","6f831b23a73720b6133a0504f873bb6a6c09ebcccf3c5efd6e0b668ff4df3e5a");
    RegisterLight(111,705109,"03acb4bea5f6af2c22595a0e2de60192d9946563c5a7c257cf587d32bdcd8882","7b9148bdcff399b28075d44ceb665015f51c63622a6b778b2b5ce1d8d6bfe30f");
    RegisterLight(112,910064,"7df09da23140f48d6dc9a67bd2c80fb55563a8c33efe691c41171a03bed7cd94","8f0d7acb177091646766da70058bd3c5baa0b146e544551460fe886f91ddc009");
    RegisterLight(113,940117,"d942f3338d328c281b6aaedc7c5e35effb6fb83e38e1ed490b18ab407d7f9e4b","9aabb3c89c04c4f692665d7de2137f403f2cb8fe43c4688a4c3723169aba3fc5");
    RegisterLight(114,714125,"bf20b68700197908ecdd1c97dba21a25fa48093446b2f2d1f5fbd5f7c61df147","4fcf6dc429d035b4490058265bcc0a6d7e2d6543fd3519fc29918b2b54ffdcd6");
    RegisterLight(115,685694,"728db391c8435ffc727f1cbbe9fff7ad31d71773a982a7f2e38afb80b689ed9c","9d5018d4917d9307073215d98ce715c389680d392a8bd266fde62a2d84d2c574");
    RegisterLight(116,965923,"f9034732b1a182ec4dc2f46165e5d63f50c729609c1d915bc142d7bf057e25e8","08f6d3cdee92e046ab8c6cdf9374719d6b17fdee9645856a3ac38322b98b7477");
    RegisterLight(117,785312,"35e640df641d7d8f8d63605c6f916824f1f8eec3f01d1b55f02a081bed5de58c","a78787d21600284d15573b687029586b867b56393f8029a77f26725d34b348d8");
    RegisterLight(118,686439,"069525bf89aa7847e83f21a8db3fb5bf0336b8855b10b0e25edb85aad8e93739","708c7f3a3d057ff13cf54f75b7cd0a0d11b4284b33a9c9af1b5c00e57b2cc8a3");
    RegisterLight(119,718759,"f006950d3b037035cdf75b04bf806f9fd06058a4682a395c6be0092a1bddcfd6","aa6ff22869706cc8d7e8cb2434df22f8380481fb675b25625b694b88c9cdb81b");
    RegisterLight(120,947705,"d08ea2e33f9547fdcf2fcede85871eab5af7ada88f39ab8d33fd1aee7bf96d30","c92d7ef964b8bb5f853395d6ee6bfbc4424e9f0163b32c01b844ca3905e71293");
    RegisterLight(121,944752,"ac486c92bb9b0c4bbf1b8b0fa91c406d74f1dde228db2d3ecc68106560585a36","e54ac2b9313db2f78d8e830d88ed62ee6b1ec4224df5f936f9d6c25bd41f4c2d");
    RegisterLight(122,805303,"ffab86bdb10b02fa5100396ee3a1a47fd951556953aa950db7d023644c71d53f","dbe9c68a0509e507c8a03a0fb0b88ca3f5860346fa65fa539e89180c94e43f9d");
    RegisterLight(123,864624,"ebf7e849d4ab284613eb370c31f0e3c3ef15ff58aaa1bcda5462ce4496632f94","a7be4d14b4de8d3f2b9fc13f6df2b4090d70fabf91c0c1ee5e41626dbc2f35ec");
    RegisterLight(124,843858,"68cde606339df0ba5047046582987148c5b461bbe98fd16ab88f0bb6162972e2","57d69dc0ec29da9430101fc23d0a57063cb25f27f9b7aedd37f34f48f8600b64");
    RegisterLight(125,917443,"36e65dfc649ba4e4dce612d9f1034e2e463482033aa114653c121eda08673eaf","852a183ad6acc19aa4971ee24b52c5ade364b35232f5d9a01a25fe82a8874180");
    RegisterLight(126,704777,"880225877ada53b21fe55ff2fb881926cecde5d6d7b9d384f52986578a9b6280","ae9799c1d6b63efb3f0af36ee5dbcd00709370dfa2cb1d068081b39fb40cdd82");
    RegisterLight(127,863388,"61aa7d471c2d97daa16219f324bc7ebb241f5c08800bc3b8ecc6d6b8d3656a83","6e79260c0fe17ccf3544665435a9a99941addcfb1c0a6d5760d9c68411a4db32");
    RegisterLight(128,708484,"46fd00a58bae5470ab1a4f34e30a36976540988a3f505c593f665399db0f4f02","f90307b7fe8bab648d7ee45562be093fd0e1fd09d26daace7ef0e39fa5196809");
    RegisterLight(129,832922,"695373d8fa37561c66ba74d7854ee32526b447cb1c8cf16d0dff8537c3acacba","ad2cb2626c6eb4af9ed5a94a127447903cf1ae4acc17fc14f0119de950323015");
    RegisterLight(130,743877,"af581d49af5ce2d557192d662fedfbb822b04c1f4cffdc02b4c767d720d3336f","e71e5021ffca5613be98866f0ddaa63d88e22abfe880a0c0d8804cfd8bad73b0");
    RegisterLight(131,964752,"a6196c83f477308f53054af7942ea72dd12a22866166568e2e3832920e88626e","9d87c6591c23cf0d5166b2e97f0d091fcf4a86ed3fa62c7f563d46e24b1092e6");
    RegisterLight(132,811747,"c56d9b25264819d477d293ad37619508a00c27bba8148e5bf45746a37935522d","38d1644e7793f43084203e120b767425919e3906cf59ff4965c37680b89bd78c");
    RegisterLight(133,1089054,"4ea1e885b7908fd1d7b61d84f8a21ac527af0fca20beaaf1c02ff4224b5fca1f","a8e4c1b4b68f9dbb5ae286768bdd02d91c8e37bc7d0fc9a4ec0fc2b2cd7324ec");
    RegisterLight(134,644103,"7eaf1e297f9f828dd7e3fefd781b265945e0715b95062bb39cd0ef23684648fa","9c9243257b071c26f855627311ebdd74b13545266621c2a23655ac0d6a2254b8");
    RegisterLight(135,868089,"5ab2976bf1f9aee157fea928275df74f8f638f43a3f44117e826892d01c3e0b9","8b90db4d4f6afc21088148cc9bfecfd3de3a620ade489ed40778da89db855ec0");
    RegisterLight(136,910473,"6f7aa8f28757e827880105da9ced810e39422bdad83d65c1c3b2411c51fb4999","9e718da34b92273c858536a62f489a9190475ebad2be7f1604a501a7c2827768");
    RegisterLight(137,880959,"967b6ddc8a0c42f9663265f755fc833e3ae754a38f58d30bde21dfbca60d5881","82436a74c3b0c490a11cfbe90e4c2b2ef35f55a470a3c147ab94bb9b4459af12");
    RegisterLight(138,785002,"9c28dcc15a9193e762a52c2beaa515bbe4b4a70a764a05e4cd52abc785ab23f3","65feb7a68c3df3201b7b61c68c15967520fd387bd05c8539120b6007a682dd3e");
    RegisterLight(139,918675,"aac096eb1f2779610c431322fdc10e83d260e8002ffbc64be66ba1edf30b75eb","79afb63117102a724cdd1680801d162f15eb5a66a80a66481cd633b750a8c2cf");
    RegisterLight(140,951287,"8249cb4f8bc1ed3f376259c8240cfe85f3116a421ea3fe13757bc5bd8901e340","1f411470da718dcd9fb91794612900b24086185f03eb20da4e88563696402b47");
    RegisterLight(141,816051,"e2e74248b51f0e3590c5ca6b74ac358eb766331b93fb3d8d15bd12bd67d29788","cf2aa875dc32a0270cb88e4a5c7441135a47a77b042ab1b03583effb196c261c");
    RegisterLight(142,860235,"c15832d8657b7c746f7f8fd0d143aad44402695d24e3302410b6624f3c8fcbb0","38c9cb7a328e3d7b08be759e3e4b29b00b2050352cf4aefd7c638bb4ca0f68ff");
    RegisterLight(143,828854,"42aab981a87b4e0e55942266d1b3b89b1f81d63e3844ab696420624f21030318","d71667d41eb5d2d44ca0d230f8b2ddad1f4caeb884c219f2317e1e3d3ca96b48");
    RegisterLight(144,878965,"ac3e54cff22420b1052bf64fa83422b5a68d65892aa02b8ddca0d0317d95edc9","e71d6601f24cb9a619d4c242b968ed36c4906695c6933b58e18ed14e48e9d27a");
    RegisterLight(145,700775,"17a1e712a948ebfb7f4576868d1d285ffff09afddcaf41dc94480db367bcb46e","afb6e54110f03f5e09546aba344bac2e7820955e81cea95c9675fc2226919f83");
    RegisterLight(146,910757,"4884c5616b39b9c65cf67c7733cebe41be5051eaab2c9e49f64cdbe220177a2a","238315195073daab5d5acd47516bd50ff12e0d32114903b9b734cf9965012def");
    RegisterLight(147,908464,"511bd612d74a3f5da365d465518d575f319c42c1e021dd3b75eee551ec4066de","438428c9741866be4e745395008c284d9de2407037a13c900c28136f1fbed752");
    RegisterLight(148,818962,"3c4c2bd1117eb74b9826e4cbaeb01e87686c9e1afaa54f9a5c10766c81b40183","773142a9221d89689b4aa3f4d6ac654d10dfb69ee6e5ee6ea1d9179a847461f9");
    RegisterLight(149,847347,"81f8181c7018dc2a37e43bab436ea72a4dd85edb11a82c522ca70613fabd15d5","65fd63d7880c74408d8a1be5a2da834aa19554474c4c1cd9f6b654b81a3f13a6");
    RegisterLight(150,753407,"664471ea09f562aae04ee0363d18825203a86357bd3d274a2ec78e4a07f30a56","f044f4225dd71fc08fd3ade508cabf28f39b4651b60ba4d5ed2eeaa829caf0ef");
    RegisterLight(151,788399,"f10a8caaf6ccb88cd1d0a2d56e5cc173dd0294742a50cd322989e7ea22d714cb","49d03133e1e6c36e0259be327b797be495a2421a57d8a131112d2673e1213c82");
    RegisterLight(152,1073265,"0f204728dc1c26c01925bf8a8e86f0ae05992c22225314044840250e307263cc","9a8362c02400b60a2fab6f04f690a6051d64a4dbebbe511238006e7e79919763");
    RegisterLight(153,1074479,"f9f7830a9cc4533be828e63a639b1a696fc7677188b483ed57c794bb28080566","1adaf56133236b8e5cc69e6f5ee5390013be64aeec3cb4c7a31229eba6665511");
    RegisterLight(154,758629,"9c22b72a867c9061a6d15b0e4308980608b3ec923ae6fc76e24e0918de38d032","07f378075eb6f656fda02185130a8308654251603398220f12a94fc0030c011e");
    RegisterLight(155,874722,"a5d9e80fe10bdb7f3a5510abbab97d1d21db5cee45d7ed30ec103dc1b6158033","c175fdfe8e6254b29969771847099b94b55ff0c4060a33473c9169369461e961");
    RegisterLight(156,813161,"bd9ba9ea13270a0ac7754c77675715e2e68816bc6ab49548edd9d952a0e41598","33a445e32df8f4b2233b0d491a5a2ca98979b7c5f1b7c9bb852cc98cc462cdd9");
    RegisterLight(157,1113432,"748780ddd4fca874dd87d462e3b5d99d6f43a4a486d681de83b1e0074b8585c1","224714b2e943a5a5637977677f45425c3f8e64e38bd8a63c963722d7aec8d312");
    RegisterLight(158,1014896,"9702481773e802565bb2b2ae6db658a1db2047319221a05e77fd098bc1b6ba8b","39c2a1cdc96dd2d2fe98788052199c3e4cc74a7c874ab757c2f9396bb9463e42");
    RegisterLight(159,622288,"b797cb84ebaf2499bd37c2dbaeb5c5f388d9ee53f3c624a408d716447b62bfeb","33e77b6b6e88b99f6387bf871d079aada5cd5bd59ebb3111ce29c56d32e3d9f4");
    RegisterLight(160,750914,"3fcc75b016613fec8ce2b23061c0dc3ee5f9a847c7df0526afe8355bbee4f952","26d94dbf2fedc28ee2c708f27fabbd0996d29f793c7165caccdf424262cf91bf");
    RegisterLight(161,807312,"519f8c77503402296bef976ccb765356cbdbce3c8d673bc2db69348ed5b502ba","9f6e3d380f800d61da255e5dfc2bad746af32ec32f7bc4baf02d69c3eb6212f4");
    RegisterLight(162,1010016,"156f901c7644aa2de855a99531c146fdec896d8095c95d031b206c6cda6b716e","911e50f54eb3df08c4fb1397676d36dd5331e13e53e8efc2e8455c96926cd587");
    RegisterLight(163,0,"","");
    RegisterLight(164,828554,"215c845da73fb1df60e46180baac8cc9b4892f971fdf2a25e0ac5b34250049d4","fc724fd555190b7375fe7bac2ab685b9cb7924c3f2f0911d7a469679cc435c55");
    RegisterLight(165,878497,"09fc02dc45d9dab9d8385cc0266a952c5337a89bd126c77bc756552db71fb0ef","b30c96c1220df1e6d6316bf2057613e1e73a6b8198b0e219b1cbe65f6416b95d");
    RegisterLight(166,949070,"464632bb56a62b73bf2e8ad8aef8e36884611d394d68a184c8639a2cb0fcc043","4f30997514dbe0c75818c0703239a9fcefd6195ff20da683123b022da073aad0");
    RegisterLight(167,541255,"d55734514987c99dbd3cb2b0bfd91fa6b991d6eb57fa6dd7c0bb9ec00b995c04","134f0830490f58bc0c4c9b515808ea8f06462dfcc6dc07da98ff1fa9eacc367b");
    RegisterLight(168,934900,"e52ecd9f291026d43c846a6e5c1cee370ef09513d8f36e0d15b6a13a97d607ab","ffc0a9596da6ab6565968d6222c42f1e43fe5cd694d864e47c792d6da9a104c4");
    RegisterLight(169,848798,"4903ac89b294956fe2d955ce5a8d360c85492173532e972e7738af27d2c3d060","23ae6a07433ec06a75b93eb0e7872358c6ba81608dceda6f98a033eddc99e43b");
    RegisterLight(170,913467,"49afc926bc0cce95cb3e38017365acd70f3fc09cbc59b637f836eb2fd371032f","4a9b0b0401ea5d2a06919d174bad292e8e9936ef4c663fabb808b418f95d09ea");
    RegisterLight(171,915694,"a7ed541c1bb4e40a4abe1ec51a37fc75c52d19135a37fa215646c5d298a59009","51fbd4bb5d5ca7f9aea1deac4432e297616e9fbef74102bea7bedc9475448c0b");
    RegisterLight(172,821044,"f259b6e6c5636bb3e37e0f108d939fffafad8ee7aa9336d1481e59dc59c3b4a7","436cab2ee68529fa53c7b547de6dda703f525e9cb0caf28a3c581563222c44e1");
    RegisterLight(173,1029736,"c5d90967b66a23710a5c037b9050bc3a8271848ae7c83f42ba3194d7c4b0f2a4","cf7655909325fd3c350dd0dd78e2420f63ddebe933b9e1ab12b2959bdc06b041");
    RegisterLight(174,851477,"80a47af9659be6dff86d2d402501a1bf9c51ff2fe37f00e6474cdc142eccba98","68f17cfecca00b2738f7570dd514a8b49be949c0dd667a5695e721bc5f700eef");
    RegisterLight(175,604202,"86b1c79d4455cc1d23c31a7251e80573ac750afaf9914e377c3ad61d021c60d9","1351f51f63c86b419be0f457ae434543011dbf37de38ca1dd8c7e3a3fc9ceba5");
    RegisterLight(176,1030653,"96f2171c011e0b4bd8044032316e3584600a1a79493c359d372447eb19c5d612","d60331d438bf23b48a3c44578fe82d88839aca29ea1b96b96f3b5643903bf208");
    RegisterLight(177,1113687,"4abb259dc749cdc9f0f8dfdb278ce0b01f4e9e14ec2ca9becd2a74fbee919af9","8200cca374b580be1b290346407536a85474347c66e2de66946eed7ce8e44ba8");
    RegisterLight(178,924923,"230f5e3fad2fb7001520ec5c292f4d1db7b2413a3efc79cd52b214351a8635f3","2efdfd084a63bf7f90e590c9a70a8a7e51d80279757ce293718f07488f1ac311");
    RegisterLight(179,872301,"f22353290de6bf56f3793519be965e698ab4bacae2b392ea563e1ece2b312727","30abe09b80dd146006afbcba9ee84d8bb5f612897a66ac6fd8c0648b8c2ec563");
    RegisterLight(180,993596,"ab40c3676237e6f20a1fe54e00a4afb537c9553ccaf55510c839ea37cf8980ff","6de1b2de56f0d2abd8dd0a30e3b6a490ef41531f82c1a1eee4391259cf5c3b50");
    RegisterLight(181,907485,"9105872146de2bb927929a90473282d85266746fe6d197058c8b2a470b8d597f","7deb7b003afcd0c2b55d83ec5c182fd190da71480fba456d5d8e986b2e55e346");
    RegisterLight(182,732688,"d7946775683bc1211441a7019f9a55afcc025b01ff3c829826532205e696e7a3","2101ffcc25b66b82cb5dda4cc02106a872b0a6cc1c0f69706b18ccec30793916");
    RegisterLight(183,851396,"0f9c762b8df30702263d07d78a74afad8630539f40098b7b8c83f1584eff3073","8063716b97bd0b875bf6501273a6a4b61d88ea004203393e39c886518f2ed29a");
    RegisterLight(184,883557,"de0f4dbf33857921e7438d4055a4f9b56ca7abca434d3ec3199fbf0d2671fc08","3e51f15ee283805783bbc702203ed221d45b02deddc3d6aebcc2e19164915895");
    RegisterLight(185,750936,"7a6b496354c6eddc485ab809f537b1267434bf279bcfb0e865b499a6d41e1cc0","51171edaba2d666f9abf4a4b9d1b5d32734e73fbd7ba9afa7fbbe7d2166e79a6");
    RegisterLight(186,761741,"420db92ade3ec72427bbc354740e6fb20445d3fe0f33846a0cfec5db3f475ddd","88a5c14deaed87616d9be1e7e8c4dbdeedeb4600f4e5c0276f67d4dcc75f3e4b");
    RegisterLight(187,900048,"f192155a31643ee25c477393e803cc3510ef3d84fe0c534ad298a7e96005976a","8319a0e0b349e36acb76d89c9f8221189c10b7a365566591d087cc50acd7a521");
    RegisterLight(188,928685,"ee47f90e2fd26e86e7437a101906cb7e0f344f2d20adb157f5aef6d2184a6b96","30bfbc64c53e53581be54ed85a86f2f18f3656180f3fe8bc0747145c4356542b");
    RegisterLight(189,966801,"36c76ca0ce204644331ea70ac3ea3fd38c2f0865193851c0e7f62cc989b6f79c","021b539d4bca664888e7ffb94a370b07884c0697815c8bb2a9a044384c6e7bf3");
    RegisterLight(190,849913,"7f7bdf37fdb385da10272ca7a78e5eddb11e524b524b3a8e6e23a085e8d8d95a","a5980a651c0cbddbe72d9b78ae82bcdb218dc0431890306a35474270acfbbbf9");
    RegisterLight(191,948763,"b7d92cd67bdfcca8e4223f9beb5fd04808019484e4d7c4e03161b9f1db8833d6","51b3516bd6f5f047d409907f363c7129443dd67cb0f745c66786ce23af825939");
    RegisterLight(192,716187,"4d391088588bc30ae6eb5dea46510ec8d6aea66cacd4ca89696866eaa7f8479f","19b07306525dc9670a11981140bb72fe62b5860e149a76883f9f990719bac749");
    RegisterLight(193,742225,"acb89d77f51cc833e1078cbd3aa889b172eab9c8cbb0b4544f8f7d4b32edef9d","ac95a13d23a7a60af4f0aa0103c337a1cd21f7b770891db421d97d582352db91");
    RegisterLight(194,1181929,"1b60edc8f61799262ad0d5070989feffadd28703feba0da9345d2d7112bf4406","669a97a0bd1adff60a17efa45859b1f9ead2d27888c8efad18a884b327acea39");
    RegisterLight(195,1024368,"c2f3bf1ce7a02c60e54a4dceca9ef20921c06b82bfbc91f068635900d2bf1315","52c872e4a0171e2bc51825ee67a199ef05e0ba17765820137f219c0ab2aae216");
    RegisterLight(196,1045441,"065147c5753ca0dd90a59ee6f7c7980b1f75131638680fd632eafdf09f345219","764a1db05fdc5e48b59ff445f37dc75de8cc457e1aeccd23486c57f86fd25eae");
    RegisterLight(197,871367,"2f93f4865ead64e5aecac64214f33c248e8cfd3e7eccfc3c507e71d499f3f827","d571f940af22c8837b98e3704122f864fade5715c4167279b85358a93ceb7148");
    RegisterLight(198,723453,"6651e3f76cea2b1a7aa0ad6a3312c05b13cedcd1a4054679dcd850549b31eaf5","c32bd1362e7f95738a2926a1ac251ebfa45ac1dd26d1e1fd7a99a8e830a17a6b");
    RegisterLight(199,647496,"4635332cdbcdd833d45f0f9e4dbf6848f4cefe3ed877f5098b20439928c86c5f","26f4d2a1155c1a4322294fa29e497a73e7c6f5d29dcf077f96fe23c3534198af");
    RegisterLight(200,759292,"979ca8964474045489a6b11479f5dd4263ab7da662f0e97120cbf2d606c9666a","6c2c23a3b978afdb12bfd6ea0bf0b56127a3989fce69c50c01d346ad726bc7dd");
}
string LightBase(){
    string url=lightHost;
    if(!url.StartsWith("https://") || url.Length<12 || url.Length>240 || url.Contains(".."))return "";
    string allowed="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._/";
    for(uint i=8;i<url.Length;i++)if(!allowed.Contains(url.SubStr(i,1)))return "";
    string host=url.SubStr(8).Split("/")[0];
    if(!host.Contains(".") || host.StartsWith(".") || host.EndsWith("."))return "";
    return url.EndsWith("/")?url:url+"/";
}
void FetchLight(CGameManiaPlanet@ app,uint n,string baseUrl){
    string dest=ShadePath(ShadeName(n));
    if(IO::FileExists(dest) || IO::FileExists(ShadeStamp(n)))throw("Existing unverified output");
    string source=ShadeOriginal(app,n);
    uint size=lightBytes[n];
    if(size<73 || size>16000000 || lightPin[n].Length!=64 || mapPin[n].Length!=64)throw("No pinned lighting");
    Net::HttpRequest@ req=Net::HttpRequest();
    req.Method=Net::HttpMethod::Get;
    req.Redirect=baseUrl=="https://github.com/ydooWoody/TurboDeloaded/releases/download/lighting-v1/";
    req.Url=baseUrl+(RoadTrack(n)?"fw620-":"")+Digits(n)+".bin";
    req.Start();
    uint start=Time::Now;
    while(!req.Finished()){
        if(shadeStop || !Ready(app) || Time::Now-start>(fetchingTrack?8000:90000) || req.ProgressDownload()>size || req.ProgressDownloadTotal()>size){
            req.Cancel();throw("Download stopped or exceeded limit");
        }
        yield();
    }
    if(req.ResponseCode()!=200)throw("Lighting HTTP "+req.ResponseCode());
    auto buf=req.Buffer();
    if(Fingerprint(buf,size)!=lightPin[n])throw("Incorrect lighting file");
    TnsLight part;
    part.data.Resize(size);part.first=8;part.last=size;part.cache=0;
    for(uint i=0;i<size;i++){
        if((i&65535)==0)yield();
        part.data[i]=buf.ReadUInt8();
    }
    if(part.word(8)!=0x0304303d || part.word(12)!=0x534b4950 || part.word(16)!=size-20 ||
       part.word(20)!=1 || part.word(24)!=8 || part.word(28)<1 || part.word(28)>8)throw("Invalid lighting chunk");
    TnsLight original;original.load(source,4);
    auto output=original.merge(part);
    if(Fingerprint(output,output.GetSize())!=mapPin[n])throw("Local merge mismatch");
    if(shadeStop || !Ready(app))return;
    ShadeWrite(dest,output);
    if(ShadeHash(dest)!=mapPin[n])throw("Lighting write failed");
    ShadeText(ShadeStamp(n),mapPin[n]);
    print("Downloaded verified lighting "+Digits(n));
}
void FetchLights(){
    try{
        auto app=cast<CGameManiaPlanet>(GetApp());
        string url=LightBase();
        if(url=="")throw("Enter an HTTPS lighting directory");
        uint missing=0;
        for(uint n=shadeFrom;n<=shadeTo && !shadeStop;n++){
            shadeStatus="Lighting "+Digits(n);
            if(!Ready(app) || !InTurbo(app))throw("Title changed");
            if(lightBytes[n]==0){missing++;continue;}
            if(!ShadeDone(n))FetchLight(app,n,url);
            yield();
        }
        shadeStatus=shadeStop?"Stopped":"Lighting checked through "+Digits(shadeTo)+(missing>0?" | unavailable "+missing:"");
    }catch{shadeStatus+=" | "+getExceptionInfo();}
    print(shadeStatus);shading=false;boardDirty=true;
}
void DownloadMenu(){
    if(lightBytes[1]==0)return;
    if(selected==163)UI::Text("163 uses original lighting");
    if(LightBase()==""){UI::Text("Set an HTTPS lighting directory to download");return;}
    bool single=lightBytes[selected]!=0 && UI::MenuItem("Download lighting for "+Digits(selected));
    if(single || UI::MenuItem("Download missing lighting 001-200")){
        shadeFrom=single?selected:1;shadeTo=single?selected:200;
        shading=true;shadeStop=false;board.IsVisible=false;startnew(FetchLights);
    }
}

#endif

#if MP4
#if DEPENDENCY_ULTIMATEMEDALSEXTENDED
bool ownsSTM=false;
class DeloadedSTM : UltimateMedalsExtended::IMedal {
    string current="";
    uint target=0;
    UltimateMedalsExtended::Config GetConfig(){
        UltimateMedalsExtended::Config config;
        config.defaultName="Super Trackmaster";
        config.icon='\\$0ff'+Icons::Circle;
        config.sortPriority=67;
        return config;
    }
    void UpdateMedal(const string &in uid){
        current=uid;target=0;
        for(uint i=0;i<shadeJobs.Length;i++){
            if(shadeJobs[i].uid==uid){target=superTime[i];break;}
        }
    }
    bool HasMedalTime(const string &in uid){
        if(uid!=current)UpdateMedal(uid);
        if(target==0)return false;
        auto app=cast<CGameManiaPlanet>(GetApp());
        return app !is null && InTurbo(app) && app.EditorBase is null && app.CurrentPlayground !is null &&
            app.RootMap !is null && app.RootMap.MapInfo !is null && app.RootMap.MapInfo.MapUid==uid;
    }
    uint GetMedalTime(){return target;}
}
void RegisterSTM(){
    auto plugin=Meta::GetPluginFromID("UltimateMedalsExtended");
    if(plugin is null || !plugin.Enabled)return;
    try{
        if(UltimateMedalsExtended::HasMedal("Super Trackmaster"))return;
        UltimateMedalsExtended::AddMedal(DeloadedSTM());
        ownsSTM=true;
        print("Ultimate Medals Extended | Super Trackmaster registered");
    }catch{print("Extended medal unavailable: "+getExceptionInfo());}
}
void ReleaseSTM(){
    if(!ownsSTM)return;
    ownsSTM=false;
    try{UltimateMedalsExtended::RemoveMedal("Super Trackmaster");}catch{}
}
#else
void RegisterSTM(){}
void ReleaseSTM(){}
#endif
#endif

#if MP4
// Campaign rewards. The arcade never calls a game race or score API.
[Setting hidden]
uint arcadeBest=0;
bool arcade=false,arcadeLive=false;
float arcX=0,arcV=0,arcSpeed=0,arcZ=0,arcTime=0,arcHit=0,arcBoost=0;
uint arcTick=0,arcMiss=0,arcResult=0,arcChain=0;
float LaneAt(int index){
    // Each target seeds one gate. A maximum one-lane transition keeps it reachable.
    int a=int(superTime[(index+199)%200]%3)-1;
    int b=int(superTime[index%200]%3)-1;
    return .31f*float(a+b);
}
void StartArcade(){
    if(stats[6]!=200)return;
    arcX=arcV=arcZ=arcTime=arcHit=arcBoost=0;
    arcSpeed=.45f;arcMiss=arcResult=arcChain=0;
    arcadeLive=true;arcTick=Time::Now;
}
void DriveArcade(){
    uint now=Time::Now;
    float elapsed=float(now-arcTick)*.001f;arcTick=now;
    if(!arcadeLive || UI::IsOverlayShown() || elapsed>.25f)return;
    float wheel=0;
    if(UI::IsKeyDown(UI::Key::LeftArrow) || UI::IsKeyDown(UI::Key::A))wheel-=1;
    if(UI::IsKeyDown(UI::Key::RightArrow) || UI::IsKeyDown(UI::Key::D))wheel+=1;
    bool braking=UI::IsKeyDown(UI::Key::Space);
    while(elapsed>0 && arcadeLive){
        float dt=Math::Min(.008f,elapsed);elapsed-=dt;
        arcTime+=dt;arcHit=Math::Max(0.0f,arcHit-dt);arcBoost=Math::Max(0.0f,arcBoost-dt);
        float top=braking?.87f:1.58f+.0045f*arcZ+(arcBoost>0?.39f:0.0f);
        arcSpeed+=(top-arcSpeed)*dt*(braking?6.0f:2.5f);
        arcV+=(wheel*3.1f-arcV)*dt*16;
        arcX+=arcV*dt;
        if(Math::Abs(arcX)>.94f){arcX=arcX<0?-.94f:.94f;arcV=0;arcSpeed=Math::Min(arcSpeed,1.05f);}
        int gate=int(arcZ);
        arcZ+=arcSpeed*dt;
        if(int(arcZ)>gate){
            if(Math::Abs(arcX-LaneAt(gate))>.286f){
                arcMiss++;arcChain=0;arcSpeed=.72f;arcHit=.45f;arcBoost=0;
            }else{
                arcChain++;
                if(arcChain%5==0)arcBoost=1.4f;
            }
            if(arcZ>=200){
                arcResult=uint(arcTime*1000)+arcMiss*1000;
                if(arcadeBest==0 || arcResult<arcadeBest)arcadeBest=arcResult;
                arcadeLive=false;
            }
        }
    }
}
float Bend(float z){
    return 290*Math::Sin(z*.18f)+130*Math::Sin(z*.39f);
}
vec2 Highway(float z,float lane,float lift=0){
    float scale=1.0f/(1.0f+z*.66f);
    float bend=(Bend(arcZ+z)-Bend(arcZ))*(1-scale);
    float bank=.14f*Math::Sin(arcZ*.2f)*(1-scale);
    return Point(800+bend+640*lane*scale,282+472*scale+bank*lane*scale*600-lift*scale);
}
void DrawArcade(int hot){
    DriveArcade();
    auto d=UI::GetBackgroundDrawList();
    int section=Math::Min(4,int(arcZ)/40);
    array<vec4> hues={vec4(.14f,.97f,1,1),vec4(.25f,1,.57f,1),vec4(.32f,.56f,1,1),vec4(1,.28f,.46f,1),vec4(.98f,.3f,1,1)};
    vec4 neon=hues[section],ink=vec4(.018f,.012f,.055f,1),white=vec4(1,1,1,1);
    vec4 sunset=vec4(.52f,.08f,.35f,1),road=vec4(.056f,.045f,.14f,1);
    d.AddRectFilled(Box(0,0,1600,900),ink);
    d.AddRectFilledMultiColor(Box(0,0,1600,332),ink,ink,sunset,sunset);
    for(int i=0;i<90;i++)d.AddCircleFilled(Point(float(i*353%1600),float(i*i*71%279)),sc*(1+i%2),vec4(1,1,1,.55f));
    d.AddCircleFilled(Point(800,246),132*sc,vec4(1,.53f,.22f,1),64);
    for(int i=0;i<10;i++)d.AddRectFilled(Box(660,189+i*16,280,2+i),sunset);
    for(int i=0;i<64;i++){
        int h=17+(i*i*53)%101;
        d.AddRectFilled(Box(i*25,334-h,26,h),ink);
        if(i%3==0)d.AddRectFilled(Box(i*25,334-h,2,h),neon);
    }
    float frac=arcZ-int(arcZ);
    for(int j=23;j>=-1;j--){
        float nearZ=float(j)-frac;
        if(nearZ<-.99f)continue;
        float farZ=nearZ+1;
        nearZ=Math::Max(-.33f,nearZ);
        d.AddQuadFilled(Highway(farZ,-1),Highway(farZ,1),Highway(nearZ,1),Highway(nearZ,-1),road);
        for(int side=-1;side<=1;side+=2){
            d.AddQuadFilled(Highway(farZ,side),Highway(farZ,side*.976f),Highway(nearZ,side*.976f),Highway(nearZ,side),arcHit>0?hues[3]:neon);
            d.AddLine(Highway(nearZ,side*.31f),Highway(farZ,side*.31f),vec4(.42f,.36f,.75f,.6f),1.6f*sc);
        }
        d.AddLine(Highway(nearZ,-1),Highway(nearZ,1),vec4(.4f,.24f,.7f,.72f),sc);
        int i=int(arcZ)+j;
        if(j>=0 && i<200){
            float x=LaneAt(i),z=farZ;
            float thick=11*sc/(1+z*.66f);
            vec4 col=j==0?white:neon;
            for(int side=-1;side<=1;side+=2){
                float edge=x+side*.286f;
                d.AddLine(Highway(z,edge),Highway(z,edge,154),col,thick);
            }
            d.AddLine(Highway(z,x-.286f,154),Highway(z,x+.286f,154),col,thick);
        }
    }
    float x=800+arcX*640;
    for(int sign=-1;sign<=1;sign+=2){
        d.AddRectFilled(Box(x+sign*64-16,715,32,59),ink);
        d.AddRectFilled(Box(x+sign*32-6,754,12,arcBoost>0?134:32),neon);
    }
    d.AddQuadFilled(Point(x-44+arcV*5,663),Point(x+44+arcV*5,663),Point(x+76,746),Point(x-76,746),white);
    d.AddRectFilled(Box(x-66,720,132,36),ink);
    d.AddRectFilled(Box(x-56,728,112,8),arcHit>0?hues[3]:neon);
    d.AddRectFilled(Box(x-34+arcV*3,676,68,31),road);
    d.AddText(Point(158,68),white,"201    /    AFTER HOURS",condensed,38*sc);
    d.AddText(Point(158,120),neon,Digits(uint(arcZ))+"  /  200     +"+arcMiss+" S     CHAIN  "+arcChain,bold,19*sc);
    d.AddText(Point(1250,67),hot==81?neon:white,"EXIT ARCADE",bold,22*sc);
    d.AddText(Point(1250,108),white,ClockText(uint(arcTime*1000)+1000*arcMiss),condensed,36*sc);
    if(!arcadeLive){
        d.AddRectFilled(Box(355,334,890,277),vec4(.01f,.02f,.06f,.96f));
        d.AddText(Point(403,353),white,arcResult==0?"A COURSE WRITTEN BY 200 STMs":"FINISH    "+ClockText(arcResult),condensed,43*sc);
        d.AddText(Point(404,419),neon,"A / D  OR  ARROWS   STEER      SPACE   BRAKE      MISS   +1 SECOND",bold,18*sc);
        d.AddText(Point(404,460),white,"Five clean gates trigger boost.     Local best   "+ClockText(arcadeBest),bold,19*sc);
        d.AddRectFilled(Box(404,514,792,65),hot==82?white:neon);
        d.AddText(Point(710,527),ink,arcResult==0?"START  201":"RUN AGAIN",condensed,30*sc);
    }
}
#endif

#if MP4
// Private session challenges. Use only the controlled car's first observed finish per stage.
bool tourPage=false,tourSurvival=false,tourArmed=false,tourDriving=false;
uint tourFlag=5,tourRecord=0,tourSeed=0,tourIndex=0,tourStrikes=0,tourTotal=0,tourLast=0,tourTarget=0;
array<uint> tourRoute,tourResults;
[Setting hidden]
uint survivalRecord=0;
uint TourStep(uint seed){return (seed*48271)%2147483647;}
void MakeTour(bool survival,bool same,uint cup=5){
    if(cup>5 || (survival && cup!=5) || Progress(survival?6:cup)!=Required(survival?6:cup))return;
    if(!same)tourRecord=0;
    tourFlag=cup;
    tourPage=true;showStats=false;tourSurvival=survival;tourArmed=tourDriving=false;
    tourTotal=tourIndex=tourStrikes=tourLast=tourTarget=0;
    if(!same || tourSeed==0)tourSeed=1+Time::Now%99999;
    uint seed=tourSeed;
    tourRoute.Resize(0);tourResults.Resize(0);
    for(uint flag=0;flag<5;flag++){
        if(cup<5 && cup!=flag)continue;
        array<uint> deck;
        for(uint i=1;i<=40;i++)deck.InsertLast(flag*40+i);
        for(uint k=40;k>1;k--){
            seed=TourStep(seed);uint p=seed%k;
            uint tmp=deck[k-1];deck[k-1]=deck[p];deck[p]=tmp;
        }
        if(cup<5){
            for(uint e=0;e<4;e++){
                for(uint i=0;i<40;i++){
                    uint n=deck[i];
                    if((n-1)/10%4==(e+tourSeed)%4 && n!=163){tourRoute.InsertLast(n);break;}
                }
            }
        }else if(survival){
            for(uint i=0;i<40;i++)tourRoute.InsertLast(deck[i]);
        }else{
            // Rotate environments across the first four flags.
            uint env=(tourSeed+flag)%4;
            for(uint i=0;i<40;i++){
                uint n=deck[i];
                if((n-1)/10%4==env && n!=163){tourRoute.InsertLast(n);break;}
            }
        }
    }
}
bool TourOver(){return tourIndex>=tourRoute.Length || tourStrikes>=3;}
void TourLaunch(){
    if(TourOver() || !tourPage || pending!="")return;
    selected=tourRoute[tourIndex];series=(selected-1)/40;
    tourPage=false;tourArmed=true;tourDriving=false;
    boardAction=50;boardDirty=true;
}
void TourWatch(CGameManiaPlanet@ app){
    if(!tourArmed)return;
    if(app is null || !InTurbo(app) || TourOver()){tourArmed=false;return;}
    if(app.CurrentPlayground is null){
        if(tourDriving && Ready(app)){tourArmed=tourDriving=false;tourPage=true;}
        return;
    }
    uint n=tourRoute[tourIndex];
    if(app.RootMap is null || app.RootMap.MapInfo is null || app.RootMap.MapInfo.MapUid!=shadeJobs[n-1].uid ||
       app.EditorBase !is null || warmUid!="" || app.CurrentPlayground.GameTerminals.Length!=1)return;
    auto terminal=app.CurrentPlayground.GameTerminals[0];
    if(terminal is null)return;
    auto car=cast<CTrackManiaPlayer>(terminal.ControlledPlayer);
    if(car is null)return;
    if(car.RaceState==CTrackManiaPlayer::ERaceState::Running)tourDriving=true;
    if(!tourDriving || car.RaceState!=CTrackManiaPlayer::ERaceState::Finished)return;
    uint ms=car.CurCheckpointRaceTime;
    if(ms==0 || ms>=3600000)return;
    tourTarget=app.RootMap.MapInfo.TMObjective_AuthorTime;
    if(tourTarget==0 || tourTarget>=3600000)return;
    tourArmed=tourDriving=false;tourLast=ms;tourResults.InsertLast(ms);
    tourTotal+=ms;tourIndex++;
    if(!tourSurvival && TourOver() && (tourRecord==0 || tourTotal<tourRecord))tourRecord=tourTotal;
    if(tourSurvival && ms>tourTarget)tourStrikes++;
    if(tourSurvival && tourIndex>survivalRecord)survivalRecord=tourIndex;
    tourPage=true;
    print("Tour stage "+tourIndex+" | "+Digits(n)+" "+ClockText(ms));
}
string TourClock(uint t){
    if(t==0)return "--:--.---";
    return ""+(t/60000)+":"+Two((t/1000)%60)+"."+Digits(t%1000);
}
int TourHit(float x,float y){
    if(x>=160 && x<470 && y>=32 && y<120)return 83;
    if(y>=674 && y<746){
        if(x>=160 && x<570)return 84;
        if(x>=590 && x<995)return 85;
        if(x>=1015 && x<1440 && !TourOver())return 86;
    }
    return 0;
}
void DrawTour(int hot){
    auto d=UI::GetBackgroundDrawList();
    vec4 white=vec4(1,1,1,1),dark=vec4(.012f,.022f,.055f,.93f),mint=vec4(.18f,.95f,.64f,1);
    vec4 accent=tourSurvival?TrophyColor(1):mint;
    d.AddRectFilled(Box(0,0,1600,900),vec4(.01f,.02f,.04f,.64f));
    d.AddText(Point(160,43),hot==83?accent:white,"<   CAMPAIGN",bold,18*sc);
    d.AddText(Point(160,108),white,tourSurvival?"LAST CAR STANDING":(tourFlag<5?tierNames[tourFlag].SubStr(3).ToUpper()+" CUP":"FIVE FLAGS"),condensed,60*sc);
    d.AddText(Point(1030,122),accent,"ROUTE    "+tourSeed+"      /      "+tourIndex+" OF "+tourRoute.Length,bold,20*sc);
    d.AddText(Point(160,202),white,tourSurvival?"200 tracks. Each finish slower than RTM costs a life. Three misses end the run.":"First finish counts. Return to the gallery after each race.     Route best   "+TourClock(tourRecord),bold,21*sc);
    uint from=tourSurvival?(Math::Min(tourIndex,uint(199))/5)*5:0;
    for(uint i=0;i<5 && from+i<tourRoute.Length;i++){
        uint slot=from+i,n=tourRoute[slot];
        int x=(tourFlag<5?288:160)+256*int(i);
        bool focus=slot==tourIndex && !TourOver();
        d.AddRectFilled(Box(x,278,250,224),focus?accent:dark);
        if(pictures[n] !is null)d.AddImage(pictures[n],Point(x+4,414),vec2(242,-132)*sc);
        else d.AddRectFilled(Box(x+4,282,242,132),vec4(.03f,.07f,.14f,1));
        d.AddRectFilled(Box(x+4,355,242,59),vec4(.01f,.03f,.04f,.76f));
        d.AddText(Point(x+18,363),white,Digits(n),condensed,32*sc);
        d.AddText(Point(x+87,378),white,envNames[(n-1)/10%4].SubStr(3).ToUpper(),bold,16*sc);
        d.AddText(Point(x+18,437),focus?dark:white,slot<tourResults.Length?TourClock(tourResults[slot]):(focus?"UP NEXT":tierNames[(n-1)/40].SubStr(3).ToUpper()),condensed,28*sc);
    }
    d.AddText(Point(160,538),accent,TourOver()?(tourStrikes>=3?"OUT OF LIVES":"ROUTE COMPLETE"):"TOTAL    "+TourClock(tourTotal),condensed,33*sc);
    if(TourOver())d.AddText(Point(160,596),white,TourClock(tourTotal),bold,19*sc);
    if(tourSurvival)d.AddText(Point(655,545),white,"LIVES   "+(3-tourStrikes)+" / 3       BEST    "+survivalRecord+" / 200",bold,21*sc);
    if(tourLast>0)d.AddText(Point(1030,598),white,"LAST   "+TourClock(tourLast)+"     RTM   "+TourClock(tourTarget),bold,17*sc);
    array<string> actions={"SHUFFLE","RESTART ROUTE","DRIVE NEXT"};
    for(int i=0;i<(TourOver()?2:3);i++){
        int x=i==0?160:(i==1?590:1015);
        bool bright=hot==84+i || i==2;
        d.AddRectFilled(Box(x,674,i==2?425:405,72),hot==84+i?accent:(bright?white:dark));
        d.AddText(Point(x+34,691),bright?dark:white,actions[i],condensed,28*sc);
    }
}
#endif

#if MP4
bool rewardsPage=false;
uint rewardFocus=0;
array<uint> gaps(7);
void NoteGap(uint i,uint rank){
    if(rank<4 && gaps[i/40]==0)gaps[i/40]=i+1;
    if(rank<5 && gaps[5]==0)gaps[5]=i+1;
    if(rank<6 && gaps[6]==0)gaps[6]=i+1;
}
uint Progress(uint r){return r<5?stats[(r+1)*7+4]:stats[r];}
uint Required(uint r){return r<5?40:200;}
int RewardHit(float x,float y){
    if(x>=160 && x<600 && y>=30 && y<120)return 87;
    if(x>=160 && x<745 && y>=180 && y<719)return 90+int((y-180)/77);
    if(x>=809 && x<1414 && y>=619 && y<691)return 97;
    if(rewardFocus==6 && stats[6]==200 && x>=809 && x<1414 && y>=526 && y<598)return 77;
    return 0;
}
void RewardAction(){
    uint r=rewardFocus;
    if(Progress(r)<Required(r)){
        uint n=gaps[r];
        if(r==6 && nearestTrack!=0)n=nearestTrack;
        if(n>0){selected=n;series=(n-1)/40;boardDirty=true;rewardsPage=false;}
        return;
    }
    if(r==6){rewardsPage=false;arcade=true;arcadeLive=false;return;}
    rewardsPage=false;
    if(tourRoute.Length>0 && tourFlag==r && !tourSurvival)tourPage=true;
    else MakeTour(false,false,r);
}
void DrawRewards(int hot){
    auto d=UI::GetBackgroundDrawList();
    vec4 white=vec4(1,1,1,1),ink=vec4(.015f,.025f,.053f,.94f),pale=vec4(.8f,.86f,.99f,1);
    array<vec4> colors={white,vec4(.25f,.95f,.46f,1),vec4(.21f,.65f,1,1),vec4(1,.32f,.27f,1),vec4(.66f,.59f,.93f,1),vec4(.2f,1,.7f,1),MedalHue(float(Time::Now%60000)*.0010472f)};
    array<string> names={"WHITE CUP","GREEN CUP","BLUE CUP","RED CUP","BLACK CUP","FIVE FLAGS","AFTER HOURS"};
    if(stats[5]!=200)names[5]="CLASSIFIED   /   I";
    if(stats[6]!=200)names[6]="CLASSIFIED   /   II";
    d.AddText(Point(160,37),hot==87?white:pale,"<   CAMPAIGN",bold,17*sc);
    d.AddText(Point(160,78),white,"Rewards",small,52*sc);
    d.AddText(Point(775,102),pale,"Select a reward to see what’s left",bold,20*sc);
    for(uint i=0;i<7;i++){
        int y=180+int(i)*77;
        bool on=rewardFocus==i;
        uint count=Progress(i),goal=Required(i);
        d.AddRectFilled(Box(160,y,585,72),on?white:ink);
        d.AddRectFilled(Box(160,y,6,72),colors[i]);
        d.AddText(Point(189,y+13),on?ink:white,names[i],condensed,30*sc);
        d.AddText(Point(526,y+19),on?ink:(count==goal?colors[i]:pale),count==goal?"UNLOCKED":""+count+" / "+goal,bold,19*sc);
        if(count>0)d.AddRectFilled(Box(166,y+68,579.0f*count/goal,4),on?ink:colors[i]);
        if(int(i)+90==hot)d.AddRect(Box(160,y,585,72),colors[i],0,2*sc);
    }
    uint r=rewardFocus;
    vec4 accent=colors[r];
    bool ready=Progress(r)==Required(r);
    d.AddRectFilled(Box(775,180,665,534),ink);
    d.AddRectFilled(Box(775,180,665,5),accent);
    d.AddText(Point(809,216),accent,r<5?"40 GOLD MEDALS   /   "+tierNames[r].SubStr(3).ToUpper():(r==5?"200 REGULAR TRACKMASTERS":"200 SUPER TRACKMASTERS"),bold,18*sc);
    d.AddText(Point(809,261),white,names[r],condensed,54*sc);
    array<string> copy;
    if(!ready && r>=5)copy={"Reward sealed.","Earn the target on every flag.","Remaining    "+(200-Progress(r))+" / 200","Choose a target below to keep going."};
    else if(r<5)copy={"A four-race tour of this flag.","One track from each environment.","Shuffle the route or race it again","to beat your combined time."};
    else if(r==5)copy={"Five races, from White to Black.","Take one finish on each flag.","Includes Jade, a new campaign theme,","and the Trackmaster victory screen."};
    else copy={"A hidden arcade beyond track 200.","200 gates. One continuous neon highway.","Also unlocks Survival and Prism.","Find your victory replay in Stats."};
    for(int i=0;i<4;i++)d.AddText(Point(809,352+39*i),pale,copy[i],bold,21*sc);
    if(r==6 && ready){
        d.AddRectFilled(Box(809,526,605,72),hot==77?white:accent);
        d.AddText(Point(838,544),ink,"SURVIVAL    /    200 TRACKS",condensed,27*sc);
    }
    if(r==6)d.AddText(Point(798,753),white,"+ $50 USD   /   FIRST VERIFIED CLEAR",condensed,27*sc);
    if(r>=5){
        d.AddText(Point(160,752),white,r==5?"2,000 PLANETS    /    200 RTMs":"200,000 PLANETS    /    200 STMs",condensed,30*sc);
        d.AddText(Point(160,803),pale,"Once per player per tier. Runs require manual verification.",bold,18*sc);
    }
    string cta=ready?(r==6?"ENTER TRACK 201":"OPEN TOUR"):"FIND NEXT TARGET";
    d.AddRectFilled(Box(809,619,605,72),hot==97?white:accent);
    d.AddText(Point(838,637),ink,cta,condensed,28*sc);
}
#endif

#if MP4
// A medal snapshot is a lead for manual review, never proof of a time or entitlement.
[Setting name="Opt in to private prize review (MP4 login and 200 medal tiers)"]
bool shareProgress=false;
[Setting name="Prize review server (HTTPS, blank disables sharing)"]
string reviewHost="";
string latestReport="",lastSent="",reviewData="";
uint lastReportAt=0;
bool posting=false;
void SendProgress(){
    try{
        string body=reviewData;
        string endpoint=reviewHost;
        if(shareProgress && endpoint.StartsWith("https://") && endpoint.Length>11 && !endpoint.Contains("@") &&
           !endpoint.Contains("?") && !endpoint.Contains("#") && !endpoint.Contains("..") && !endpoint.Contains("\\")){
            Net::HttpRequest@ req=Net::HttpRequest();
            req.Method=Net::HttpMethod::Post;
            req.Url=endpoint+"/v1/progress";
            req.Redirect=false;req.Body=body;
            req.Start();
            uint start=Time::Now;
            while(!req.Finished()){
                if(!shareProgress || reviewHost!=endpoint || Time::Now-start>15000){req.Cancel();break;}
                yield();
            }
            if(req.Finished() && req.ResponseCode()==204)lastSent=endpoint+"|"+body;
            else print("Prize review sync unavailable.");
        }
    }catch{print("Prize review not sent.");}
    posting=false;
}
void CheckReport(CGameManiaPlanet@ app){
    if(posting || !shareProgress || reviewHost=="" || latestReport.Length!=200 || boardDirty ||
       board is null || !board.IsVisible || !Ready(app) || !InTurbo(app) || app.Network is null)return;
    if(lastReportAt!=0 && Time::Now-lastReportAt<10000)return;
    auto net=cast<CTrackManiaNetwork>(app.Network);
    if(net is null || net.PlayerInfo is null || net.PlayerInfo.Login=="")return;
    string login=net.PlayerInfo.Login.ToLower();
    if(login.Contains("|") || login.Length>64)return;
    reviewData=login+"|"+latestReport;
    if(lastSent==reviewHost+"|"+reviewData)return;
    lastReportAt=Time::Now;posting=true;startnew(SendProgress);
}
#endif

#if MP4
// The MP4 Stadium road also applies engine-off to the edge strips.
// Use the player's Turbo block variants only for the 18 audited placements.
string RoadId(uint k){
    return "StadiumRoadMainFW"+(k==1?"Slope":k==2?"Tilt":"");
}
string RoadStock(uint k){
    return "GameData/Stadium/ConstructionBlockInfo/ConstructionBlockInfoClassic/"+RoadId(k)
        +(k==0?".TMEDClassic.Gbx":".EDClassic.Gbx");
}
// Counts in order: flat air, flat ground, slope air, banked air.
string RoadCounts(const string &in uid){
    if(uid=="henG2rvwIqldWA5xUXslzHqPNx2")return "1011"; // 033
    if(uid=="BnAOBU_K39tq5htTW3ZgT3BMuIb")return "0100"; // 074
    if(uid=="W5yu8oAEW4mGHyTw43lSBNPH4pi")return "2100"; // 080
    if(uid=="_6xGeek0C7AI1LwKjwK1BpTIbKb")return "4000"; // 119
    if(uid=="xypQ7MiV05aoZYT1vL0iPCoEeWb" || uid=="alILbsbtcdzR1bYJDDd36n26MGm")return "1000"; // 153, 198
    if(uid=="IKqb2swC6CcHFVatZHrgFDNl_X6" || uid=="7EGpoJtHofcOpM39m0fAa4oucA3" ||
       uid=="09AzYGtROh3KKMGwgwP2kCDIgam" || uid=="W4iaUP7IyYxcbDOjSXYVjs9On5g" ||
       uid=="yl0KhVnZE_mrmnFzGaIX4XLpw42")return "0001"; // 077, 113, 116, 120, 191
    return "";
}
// MP4 reloads the map-specific Stadium block table on a track switch.
// A retained handle alone can point to a retired block with an empty IdName.
string roadCopyUid="";
bool needRoadUpdate=false;
bool RoadFilesReady(const string &in uid){
    string c=RoadCounts(uid);
    if(c=="")return true;
    if(entries.Length<1287)return false;
    string root=Folder(IO::FromAppFolder(""));
    if(root=="")return false;
    for(uint k=0;k<3;k++){
        if(c[k==0?0:k+1]==48 && (k!=0 || c[1]==48))continue;
        for(uint i=0;i<3;i++){
            auto e=entries[1278+3*k+i];
            if(!Same(root+"GameData/"+e.path,e))return false;
        }
    }
    return true;
}
void RoadMapChanged(const string &in uid){
    if(uid==roadCopyUid)return;
    for(uint k=4;k<7;k++)@raceCopies[k]=null;
    roadCopyUid=uid;
}
bool RoadCold(const string &in uid){
    RoadMapChanged(uid);
    string c=RoadCounts(uid);
    if(c=="" || entries.Length<1287)return false;
    for(uint i=0;i<4;i++){
        if(c[i]==48)continue;
        uint k=i<2?0:i-1;
        if(!IO::FileExists(IO::FromAppFolder("GameData/"+entries[1278+3*k].path)))continue;
        if(raceCopies[4+k] is null || string(raceCopies[4+k].IdName)!=RoadId(k))return true;
    }
    return false;
}
// An in-session plugin upgrade can introduce new loose folders after the
// collection was mounted. Refresh only the two parents and their new children.
void IndexRoadFiles(){
    array<string> parents={"GameData/Stadium/Media/","GameData/Stadium/Media/Solid/Road/Main/"};
    for(uint i=0;i<parents.Length;i++){
        string folder=parents[i]+"TDFreewheel/";
        auto child=Fids::GetGameFolder(folder);
        if(child !is null)continue;
        auto parent=Fids::GetGameFolder(parents[i]);
        if(parent is null)continue;
        Fids::UpdateTree(parent,false);
        @child=Fids::GetGameFolder(folder);
        if(child !is null)Fids::UpdateTree(child,true);
    }
}
class RoadLease {
    CGameCtnBlockInfo@ host;
    CGameCtnBlockInfo@ donor;
    CGameCtnBlockInfoVariantAir@ air;
    CGameCtnBlockInfoVariantGround@ ground;
    uint airCount,groundCount;
}
array<RoadLease@> roads;
string roadUid="";
uint roadAt=0;
bool roadActive=false;
bool RoadTrack(uint n){
    return n>0 && n<=shadeJobs.Length && RoadCounts(shadeJobs[n-1].uid)!="";
}
// The editor owns separate block copies. Resolve them on a throwaway copy,
// then require the same corrected variants on the real lighting pass.
void CheckRoadEditor(CGameCtnChallenge@ map,const string &in uid,bool warm){
    string c=RoadCounts(uid);
    if(c=="")return;
    if(warm){RoadMapChanged("");RoadMapChanged(uid);}
    else if(roadUid!=uid || roads.Length==0)throw("Missing Stadium road variants");
    array<uint> hits(4);
    for(uint j=0;j<map.Blocks.Length;j++){
        auto b=map.Blocks[j];
        if(b is null || b.BlockInfo is null)continue;
        int slot=CopySlot(string(b.BlockInfo.IdName));
        if(slot<4)continue;
        uint k=uint(slot-4);
        print("Road editor "+RoadId(k)+" ground="+b.IsGround+" info="+b.BlockInfoVariantIndex+
            " mobil="+b.MobilIndex+","+b.MobilVariantIndex+" warm="+warm);
        // On warm-up the editor chooses its own stock visual. It is only
        // used to identify the editor's host, never saved or used to bake.
        if(b.BlockInfoVariantIndex!=0 || (b.IsGround && slot!=4) ||
           (!warm && (b.MobilIndex!=0 || b.MobilVariantIndex!=0)))
            throw("Unexpected Stadium road variant");
        if(warm){
            if(raceCopies[slot] !is null && raceCopies[slot] !is b.BlockInfo)throw("Ambiguous editor road");
            @raceCopies[slot]=b.BlockInfo;
        }else{
            bool found=false;
            for(uint i=0;i<roads.Length;i++){
                auto r=roads[i];
                if(b.BlockInfo !is r.host)continue;
                CGameCtnBlockInfoVariant@ v;
                if(b.IsGround && r.host.VariantBaseGround is r.donor.VariantBaseGround)@v=r.host.VariantBaseGround;
                if(!b.IsGround && r.host.VariantBaseAir is r.donor.VariantBaseAir)@v=r.host.VariantBaseAir;
                if(v is null || v.Mobils00.Length!=1 || b.BlockUnitsE.Length!=v.BlockUnitInfos.Length)continue;
                auto model=cast<CGameCtnBlockInfoMobil>(v.Mobils00[0]);
                found=model !is null && model.SolidCache !is null;
            }
            if(!found)throw("Editor did not instantiate "+RoadId(k));
        }
        hits[k==0?(b.IsGround?1:0):k+1]++;
    }
    for(uint i=0;i<4;i++)if(hits[i]!=uint(c[i]-48))throw("Editor road count mismatch");
    print("Stadium freewheel editor "+uid+" checked "+c+" warm="+warm);
}
void RestoreRoads(){
    for(int i=int(roads.Length)-1;i>=0;i--){
        auto r=roads[i];
        try{
            if(r.airCount>0 && r.host.VariantBaseAir is r.donor.VariantBaseAir)@r.host.VariantBaseAir=r.air;
            if(r.groundCount>0 && r.host.VariantBaseGround is r.donor.VariantBaseGround)@r.host.VariantBaseGround=r.ground;
            if((r.airCount>0 && r.host.VariantBaseAir is r.donor.VariantBaseAir) ||
               (r.groundCount>0 && r.host.VariantBaseGround is r.donor.VariantBaseGround))continue;
            roads.RemoveAt(i);
        }catch{print("Stadium freewheel release pending");}
    }
    if(roads.Length==0){
        if(roadUid!=""){
            print("Stadium freewheel released "+roadUid);
            RoadMapChanged("");
        }
        roadUid="";roadActive=false;
    }
}
bool RoadPair(CGameCtnBlockInfoVariant@ before,CGameCtnBlockInfoVariant@ after,uint k){
    uint units=k==0?1:2;
    if(before is null || after is null || before is after || before.Mobils00.Length!=2 ||
        after.Mobils00.Length!=1 || before.CardinalDir!=after.CardinalDir ||
        before.BlockUnitInfos.Length!=units || after.BlockUnitInfos.Length!=units)return false;
    auto a=cast<CGameCtnBlockInfoMobil>(before.Mobils00[0]);
    auto b=cast<CGameCtnBlockInfoMobil>(after.Mobils00[0]);
    if(a is null || b is null || b.SolidFid is null || !AtHeight(a.GeomTranslation,b.GeomTranslation) ||
        !AtHeight(a.GeomRotation,b.GeomRotation))return false;
    for(uint i=0;i<units;i++){
        auto u=before.BlockUnitInfos[i];auto v=after.BlockUnitInfos[i];
        if(u is null || v is null || u.OffsetE.x!=v.OffsetE.x || u.OffsetE.y!=v.OffsetE.y ||
            u.OffsetE.z!=v.OffsetE.z || u.ClipsE.Length!=v.ClipsE.Length)return false;
        for(uint f=0;f<u.ClipsE.Length;f++)if((u.ClipsE[f] is null)!=(v.ClipsE[f] is null))return false;
    }
    return true;
}
void BeginRoads(const string &in uid){
    RestoreRoads();
    string c=RoadCounts(uid);
    if(c=="" || roadCopyUid!=uid || roads.Length>0 || entries.Length<1287)return;
    auto app=cast<CGameManiaPlanet>(GetApp());
    if(!Ready(app) || app.CurrentPlayground !is null || app.EditorBase !is null)return;
    string root=Folder(IO::FromAppFolder(""));
    if(root=="")return;
    try{
        for(uint k=0;k<3;k++){
            uint air=c[k==0?0:k+1]-48,ground=k==0?c[1]-48:0;
            if(air+ground==0)continue;
            uint n=1278+3*k;
            for(uint j=0;j<3;j++){
                auto e=entries[n+j];
                if(!Same(root+"GameData/"+e.path,e))throw("Run Install / Resume for "+RoadId(k));
            }
            if(roads.Length==0)IndexRoadFiles();
            RoadLease@ r=RoadLease();
            @r.host=raceCopies[4+k];
            @r.donor=MagnetFile(entries[n].path,RoadId(k));
            if(r.host is null || string(r.host.IdName)!=RoadId(k) || r.donor is null || r.host is r.donor ||
                r.host.EdWaypointType!=r.donor.EdWaypointType)throw("Source mismatch "+RoadId(k));
            @r.air=r.host.VariantBaseAir;@r.ground=r.host.VariantBaseGround;
            if((air>0 && !RoadPair(r.air,r.donor.VariantBaseAir,k)) ||
               (ground>0 && !RoadPair(r.ground,r.donor.VariantBaseGround,k)))throw("Layout mismatch "+RoadId(k));
            r.airCount=air;r.groundCount=ground;
            roads.InsertLast(r);
        }
        roadUid=uid;roadAt=Time::Now;
        for(uint i=0;i<roads.Length;i++){
            auto r=roads[i];
            if(r.airCount>0)@r.host.VariantBaseAir=r.donor.VariantBaseAir;
            if(r.groundCount>0)@r.host.VariantBaseGround=r.donor.VariantBaseGround;
        }
        print("Stadium freewheel prepared "+roads.Length+" for "+uid);
    }catch{print("Stadium freewheel unavailable "+getExceptionInfo());RestoreRoads();}
}
void TickRoads(CGameManiaPlanet@ app){
    if(roads.Length==0)return;
    if(app is null || !InTurbo(app) || app.EditorBase !is null){RestoreRoads();return;}
    if(app.CurrentPlayground is null || app.RootMap is null || app.RootMap.MapInfo is null){
        if(roadActive || Time::Now-roadAt>60000 || (!app.Operation_InProgress && Time::Now-roadAt>3000))RestoreRoads();
        return;
    }
    if(app.RootMap.MapInfo.MapUid!=roadUid){RestoreRoads();return;}
    if(roadActive || app.Operation_InProgress || app.CurrentPlayground.Interface is null || app.RootMap.Blocks.Length==0)return;
    uint hits=0;
    for(uint i=0;i<roads.Length;i++){
        auto r=roads[i];uint air=0,ground=0;
        for(uint j=0;j<app.RootMap.Blocks.Length;j++){
            auto b=app.RootMap.Blocks[j];
            if(b is null || b.BlockInfo !is r.host || b.BlockInfoVariantIndex!=0 ||
                b.MobilIndex!=0 || b.MobilVariantIndex!=0)continue;
            CGameCtnBlockInfoVariant@ v;
            if(b.IsGround && r.host.VariantBaseGround is r.donor.VariantBaseGround)@v=r.host.VariantBaseGround;
            if(!b.IsGround && r.host.VariantBaseAir is r.donor.VariantBaseAir)@v=r.host.VariantBaseAir;
            if(v is null || v.Mobils00.Length!=1 || b.BlockUnitsE.Length!=v.BlockUnitInfos.Length)continue;
            auto model=cast<CGameCtnBlockInfoMobil>(v.Mobils00[0]);
            if(model is null || model.SolidCache is null)continue;
            if(b.IsGround)ground++;else air++;
        }
        if(air!=r.airCount || ground!=r.groundCount){
            print("Stadium freewheel placement mismatch "+r.host.IdName+" air="+air+" ground="+ground);
            RestoreRoads();return;
        }
        print("Stadium freewheel "+r.host.IdName+" air="+air+" ground="+ground);
        hits+=air+ground;
    }
    roadActive=true;
    print("Stadium freewheel verified "+hits+" placements on "+roadUid);
}
#endif

