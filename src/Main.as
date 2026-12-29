#if MP4
// Use the original title and its stock station, Solo and map APIs.
const string title = "TMTurbo@nadeolabs";
const string menuPath = "media/manialinks/nadeo/tmconsole/menus/mainmenu.script.txt";
bool requested = false;
bool seenSolo = false;
bool leaving = false;
uint blankTicks = 0;
string pending = "";
string pendingUid = "";
uint pendingGroup = 0;

bool Idle(CGameManiaPlanet@ app) {
    if (app is null || app.ManiaPlanetScriptAPI is null || app.Operation_InProgress ||
        app.CurrentPlayground !is null || app.EditorBase !is null) return false;
    auto api = app.ManiaPlanetScriptAPI;
    return api.UserMgr !is null && api.UserMgr.MainUserLogged &&
        !api.ActiveContext_ClassicDialogDisplayed && !api.ActiveContext_ManialinkBrowserDisplayed;
}
bool InTurbo(CGameManiaPlanet@ app) {
    return app.LoadedManiaTitle !is null && app.LoadedManiaTitle.TitleId == title;
}
bool Ready(CGameManiaPlanet@ app) {
    return Idle(app) && InTurbo(app) && app.MenuManager !is null &&
        app.LoadedCore !is null && app.ManiaTitleControlScriptAPI !is null &&
        app.ManiaTitleControlScriptAPI.IsReady && app.MenuManager.MenuCustom_CurrentManiaApp !is null;
}
bool EmptyFrontPage(CGameManiaPlanet@ app) {
    if (!Ready(app) || app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame != "FrameMenuCustom") return false;
    auto page = app.MenuManager.MenuCustom_CurrentManiaApp;
    return page.UILayers.Length == 0 && page.ManiaAppUrl.Replace("\\","/").ToLower() == menuPath;
}
void Main() {
    if(IO::FileExists(IO::FromDataFolder("Plugins/TurboNativeSolo.op")) || IO::FolderExists(IO::FromDataFolder("Plugins/TurboNativeSolo"))){
        print("Remove the old TurboNativeSolo plugin and reload TurboDeloaded.");return;
    }
    deloadedActive=true;
    ShadeInit();
    RegisterSTM();
    LoadPhotosIndex();
    @condensed=UI::LoadFont("Oswald-Bold.ttf",44);
    @bold=UI::LoadFont("Montserrat-Bold.ttf",20);
    @small=UI::LoadFont("Oswald.ttf",20);
    Catalog();
    LoadInputs();
    LoadRecipes();
    UpgradeRecords();
    Bundle();
    CheckLocalBuild();
    bool checkedAtLagoon=false;
    while (true) {
        sleep(250);
        if (job != 0) {
            // Keep Solo navigation alive if Openplanet aborts a slow file job.
            await(startnew(RunSetup));
            if (job != 0) {
                statusLine = "Setup interrupted. Check the Openplanet log before resuming.";
                job = 0;
            }
            continue;
        }
        auto app = cast<CGameManiaPlanet>(GetApp());
        if (restartNeeded || !Idle(app)) { blankTicks = 0; continue; }
        string frame = app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame;
        bool atLagoon=app.LoadedManiaTitle !is null && StockTitle(app.LoadedManiaTitle.TitleId) && frame=="FrameMenuCustom";
        if(!atLagoon) checkedAtLagoon=false;
        if(useLagoon && !lagoonReady && ((!lagoonTried && InTurbo(app)) || (atLagoon && !checkedAtLagoon))){
            checkedAtLagoon=atLagoon;
            await(startnew(PrepareStock));
            continue;
        }
        if (!InTurbo(app) || frame == "FrameManiaPlanetMain") {
            requested = seenSolo = leaving = false;
            boardPlay=false;
            blankTicks = 0;
            pending = pendingUid = "";
            continue;
        }
        if(EmptyFrontPage(app) && blankTicks<8)++blankTicks;
    }
}
void Probe(const string &in path) {
    auto f = Fids::GetGame("GameData/" + path);
    if (f is null || f.ByteSize == 0) print("Unresolved in this menu: " + path);
    else print("Visible: " + path + " bytes=" + f.ByteSize);
}
// A file visible in GameData and a registered map block are different things.
// Only inspect existing Valley articles, with no forced load or game writes.
void ValleyReport(CGameManiaPlanet@ app) {
    string base="Valley/GameCtnBlockInfo/GameCtnBlockInfoClassic/";
    array<string> ids={"TunnelRoad4WayToHighwayLeft","TunnelRoad4WayToHighwayRight",
        "TunnelHighwayEntryGrassSlopeBase2","TunnelRoad4WayEntryGrassSlopeBase2",
        "Road4WayCheckpointScreen","Road4WayLandingRamp","CE_Airship"};
    for(uint i=0;i<ids.Length;i++)Probe(base+ids[i]+".EDClassic.Gbx");
    Probe("Valley/Media/Solid/Tunnel/Road4wayToHighwayLeft.Solid.Gbx");
    Probe("Valley/Media/Solid/Tunnel/Road4wayToHighwayRight.Solid.Gbx");
    auto catalog=app.GlobalCatalog;
    if(catalog is null)return;
    for(uint i=0;i<catalog.Chapters.Length;i++){
        auto ch=catalog.Chapters[i];
        if(ch is null || ch.CollectionFid is null)continue;
        string root=string(ch.CollectionFid.FileName).ToLower();
        if(root!="valley.collection.gbx" && root!="valleyce.collection.gbx")continue;
        string found="";
        for(uint j=0;j<ch.Articles.Length;j++){
            auto a=ch.Articles[j];
            if(a is null)continue;
            string key=a.IdentId.GetName();
            if(key.ToLower().Contains("tohighway"))print("Similar article "+key);
            if(ids.Find(key)<0)continue;
            found+=key+" ";
            if(a.CollectorFid !is null)print("Valley article "+key+" "+Fids::GetFullPath(a.CollectorFid));
        }
        print(root+" registered targets: "+found);
    }
}
void Report() {
    print("Turbo resource sample. A menu lookup cannot certify a race.");
    array<string> envs = {"Canyon","Valley","Lagoon","Stadium"};
    for (uint i=0; i<4; i++) {
        string ext = i==3 ? ".TMCollection.Gbx" : ".Collection.Gbx";
        Probe("Collections/" + envs[i] + "CE" + ext);
    }
    Probe("Canyon/GameCtnBlockInfo/GameCtnBlockInfoClassic/CE_HelicoStart.EDClassic.Gbx");
    Probe("Valley/GameCtnBlockInfo/GameCtnBlockInfoClassic/CE_AirshipDiag.EDClassic.Gbx");
    Probe("Lagoon/GameCtnBlockInfo/GameCtnBlockInfoClassic/CE_PodiumPlatformCrane.EDClassic.Gbx");
    Probe("Stadium/ConstructionBlockInfo/ConstructionBlockInfoClassic/StadiumDecoPalm.EDClassic.Gbx");
    Probe("CommonTMCE/Media/Material/HelicoDyna.Material.Gbx");
    auto app=cast<CGameManiaPlanet>(GetApp());
    if(Ready(app))ValleyReport(app);
}
void RenderMenu() {
    if(!deloadedActive)return;
    auto app = cast<CGameManiaPlanet>(GetApp());
    if(app !is null && app.CurrentPlayground !is null && app.EditorBase is null && InTurbo(app) && app.RootMap !is null){
        auto race=cast<CTrackManiaRaceInterface>(app.CurrentPlayground.Interface);
        if(race !is null && race.ManialinkScriptHandler !is null && UI::MenuItem("Turbo | Pause race")){
            race.ManialinkScriptHandler.ShowInGameMenu();
        }
        if(UI::MenuItem("Turbo | Leave race for campaign"))app.BackToMainMenu();
        return;
    }
    if(shading){if(UI::MenuItem("Turbo | Stop after this shadow job"))shadeStop=true;return;}
    if (!Idle(app)) return;
    if (app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame == "FrameManiaPlanetMain") {
        if (UI::MenuItem("Turbo | Setup and repair")) showSetup = true;
        if (job != 0 || restartNeeded) return;
        for (uint i=0; i<app.Stations.Length; i++) {
            auto station = app.Stations[i];
            if (station is null || station.Title is null || station.Title.TitleId != title) continue;
            if (UI::MenuItem("Turbo | Enter station")) {
                app.ManiaPlanetScriptAPI.EnterTitle(title);
                return;
            }
            break;
        }
        if (UI::MenuItem("Turbo | Check resources in log")) Report();
        return;
    }
    if (job != 0 || restartNeeded || !Ready(app)) return;
    if (HasBoard() && app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame == "FrameMenuCustom") {
        ShadeMenu();
        if (UI::MenuItem("Turbo | Return to stations")) boardAction=52;
        if (UI::MenuItem("Turbo | Check resources in log")) Report();
        return;
    }
    if (EmptyFrontPage(app)) {
        if (UI::MenuItem("Turbo | Return to stations")) {
            leaving = true;
            app.MenuManager.MenuCustom_CurrentManiaApp.Menu_Quit();
        }
        return;
    }

}
#endif

#if MP4
// After a Turbo collection, exercise the actual in-game serializer even if
// older compatibility files are already installed. No writes or fallback paths.
void CheckLocalBuild() {
    try {
        string op=Folder(IO::FromDataFolder(""));
        if(op.Length<2)return;
        string parent=op.SubStr(0,op.Length-1);
        string turboData=parent.SubStr(0,parent.LastIndexOf("/")+1)+"OpenplanetTurbo/";
        if(!IO::FileExists(turboData+"PluginStorage/TurboDeloaded/verified-1016-v0612.txt"))return;
        uint ok=0;
        for(uint i=0;i<entries.Length;i++) {
            Entry@ r=entries[i];
            if(r.inputId<902 || r.inputId>=1015)continue;
            NamedInput@ spec=inputs[r.inputId];
            string file=FindExisting(turboData+"Extract/GameData/",spec.path);
            if(file!="" && Sized(file,spec.size)){
                MemoryBuffer@ localBytes=ReadPart(file,0,spec.take);
                if(Fingerprint(localBytes,spec.take)==spec.digest){
                    MemoryBuffer@ built=RouteBytes(localBytes,r);
                    if(Fingerprint(built,r.convertedBytes)==r.convertedDigest){ok++;continue;}
                }
            }
            print("Local construction unavailable: "+r.path);
        }
        print("Local GBX construction verified "+ok+"/153 using Turbo exports only.");
    }catch{print("Local GBX verification skipped: "+getExceptionInfo());}
}
#endif
