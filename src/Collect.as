// Common input list. Only ask the running game for its own mounted files.
class NamedInput {
    string host, path, digest;
    uint size;
    uint take;
    bool verified=false;
}
array<NamedInput@> inputs;
void InputFile(const string &in host, const string &in path, uint size, const string &in digest) {
    NamedInput@ spec=NamedInput();
    spec.host=host;
    spec.path=path;
    spec.size=size;
    spec.take=size;
    spec.digest=digest;
    inputs.InsertLast(spec);
}
string FindExisting(const string &in root, const string &in key) {
    string full=root+key;
    string leaf=key.SubStr(key.LastIndexOf("/")+1);
    if (IO::FileExists(full) && !IO::FolderExists(full)) return full;
    if (IO::FileExists(full+leaf)) return full+leaf;
    if (IO::FileExists(full+"/"+leaf)) return full+"/"+leaf;
    return "";
}
bool RequestNamed(NamedInput@ spec) {
    string key=spec.path;
    string root=IO::FromDataFolder("Extract/GameData/");
    if (key.Contains("..") || key.Contains(":") || key.StartsWith("/") ||
        key.ToLower().Contains("music") || FindExisting(root,key)!="") return false;
    string expected="GameData/"+key;
    auto fid=Fids::GetGame(expected);
    // Turbo reports a rounded KiB count. Small files can legitimately report zero.
    if (fid is null) return false;
    if (spec.host=="M") {
        if (!key.StartsWith("Collections/")) return false;
#if MP4
        // An unmounted placeholder points to itself. Wait for a real pack.
        if (fid.ByteSize==0 && (fid.Container is null || !string(fid.Container.FileName).ToLower().EndsWith(".pak"))) return false;
#else
        return false;
#endif
    } else if (fid.ByteSize==0 && spec.size>=1024) return false;
    string actual=Fids::GetFullPath(fid).Replace("\\","/");
    if (actual.ToLower()!=expected.ToLower() || !actual.EndsWith("/"+string(fid.FileName))) return false;
    return Fids::Extract(fid,false);
}

#if TURBO
bool collecting=false, stopRequested=false, showCollection=false, runRequested=false;
uint verifiedCount=0, requiredFiles=0;
string resultText="Waiting for Turbo's menu.";
string requestFile, readyFile;
bool TurboIdle() {
    auto game=cast<CGameManiaPlanet>(GetApp());
    return game !is null && game.LoadedManiaTitle !is null &&
        game.LoadedManiaTitle.TitleId=="TMTurbo@nadeolabs" && game.EditorBase is null &&
        game.CurrentPlayground is null && !game.Operation_InProgress;
}
bool ValidExport(const string &in path, NamedInput@ spec) {
    if (path=="" || IO::FileSize(path)!=spec.size) return false;
    IO::File f(path,IO::FileMode::Read);
    MemoryBuffer@ data=f.Read(spec.take);
    f.Close();
    if (data is null || data.GetSize()!=spec.take) return false;
    data.Seek(0);
    return Crypto::Sha256(data.ReadToBase64(spec.take)).ToLower()==spec.digest;
}
// Keep the parent nodes alive while Turbo registers the referenced filenames.
// A menu transition suspends this same coroutine. Never restart at input zero.
bool CollectorReady() {
    while (!stopRequested && !TurboIdle()) sleep(300);
    return !stopRequested;
}
void LoadParents(const string &in suffix, uint limit, const string &in label) {
    array<CMwNod@> held;
    for (uint i=0; i<inputs.Length; i++) {
        NamedInput@ spec=inputs[i];
        if (spec.host!="T" || !spec.path.ToLower().EndsWith(suffix)) continue;
        if (!CollectorReady()) return;
        string path="GameData/"+spec.path;
        auto fid=Fids::GetGame(path);
        if (fid is null || fid.ByteSize>limit || Fids::GetFullPath(fid).Replace("\\","/").ToLower()!=path.ToLower()) {
            print("Parent unavailable: "+path);
            continue;
        }
        auto model=Fids::Preload(fid);
        if (model !is null) held.InsertLast(model);
        resultText=label+"   "+held.Length+" loaded   |   "+verifiedCount+" / "+requiredFiles+" verified";
        sleep(35);
    }
    print(label+" loaded "+held.Length);
    VerifyPass(true);
}
void VerifyPass(bool extract) {
    string root=IO::FromDataFolder("Extract/GameData/");
    for (uint i=0; i<inputs.Length; i++) {
        NamedInput@ spec=inputs[i];
        if (spec.host!="T" || spec.verified) continue;
        if (!CollectorReady()) return;
        string file=FindExisting(root,spec.path);
        if (extract && file=="") {
            RequestNamed(spec);
            file=FindExisting(root,spec.path);
        }
        if (file!="" && ValidExport(file,spec)) {
            spec.verified=true;
            verifiedCount++;
        }
        resultText=(extract ? "Collecting" : "Checking saved files")+"   "+verifiedCount+" / "+requiredFiles+" verified";
        if (file!="" || i%16==0) yield();
    }
}
void LoadTankParents(){
    array<string> paths={"GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClip/ArenaTurboFreeClipTankRemover.EDClip.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClip/ArenaTurboFreeClipTank.EDClip.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClip/ArenaTurbo2FreeClipTank.EDClip.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClip/ArenaTurboFreeClipTankLeft.EDClip.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClip/ArenaTurboFreeClipTankRight.EDClip.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClip/ArenaTurbo2FreeClipTankLeft.EDClip.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClip/ArenaTurbo2FreeClipTankRight.EDClip.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClip/ArenaFWFreeClipTank.EDClip.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClassic/Cliff12RoadHighTurbo.EDClassic.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClassic/Cliff12RoadMedTurboLeft.EDClassic.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClassic/Cliff12RoadMedTurbo.EDClassic.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClassic/Cliff12RoadHighTurboLeft2.EDClassic.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClassic/Cliff12RoadHighTurboLeft.EDClassic.Gbx",
        "GameData/CanyonCE/GameCtnBlockInfo/GameCtnBlockInfoClassic/Cliff12RoadHighTurbo2.EDClassic.Gbx"};
    array<CMwNod@> held;
    for(uint i=0;i<paths.Length;i++){
        if(!CollectorReady())return;
        auto f=Fids::GetGame(paths[i]);
        if(f is null || f.ByteSize>128 || Fids::GetFullPath(f).Replace("\\","/").ToLower()!=paths[i].ToLower())continue;
        auto n=Fids::Preload(f);if(n !is null)held.InsertLast(n);
        sleep(35);
    }
    VerifyPass(true);
}
void CollectMounted() {
    verifiedCount=0;
    for (uint i=0; i<inputs.Length; i++) inputs[i].verified=false;
    VerifyPass(false);
    if (!stopRequested && verifiedCount<requiredFiles) LoadParents(".tmedclassic.gbx",128,"Loading road blocks");
    if (!stopRequested && verifiedCount<requiredFiles) LoadParents(".edclassic.gbx",128,"Loading blocks");
    if (!stopRequested && verifiedCount<requiredFiles) LoadTankParents();
    if (!stopRequested && verifiedCount<requiredFiles) LoadParents(".solid.gbx",8192,"Loading models");
    if (!stopRequested && verifiedCount<requiredFiles) { sleep(500); VerifyPass(false); }
    resultText="Verified "+verifiedCount+" / "+requiredFiles;
    if (stopRequested) resultText+=". Paused. Resume here when ready.";
    else if (verifiedCount==requiredFiles) {
        if (IO::FileExists(requestFile) && !IO::FileExists(readyFile)) IO::Move(requestFile,readyFile);
        resultText+=". Close Turbo and return to MP4 stations to finish setup.";
    } else {
        string first="";
        uint changed=0;
        for (uint i=0; i<inputs.Length; i++) {
            NamedInput@ spec=inputs[i];
            if (spec.host!="T" || spec.verified) continue;
            bool existing=FindExisting(IO::FromDataFolder("Extract/GameData/"),spec.path)!="";
            if (existing) changed++;
            string reason=(existing ? "Different export preserved: " : "Unavailable: ")+spec.path;
            if (first=="") first=reason;
            print(reason);
            if (i%16==0) yield();
        }
        resultText+=". "+first+". "+changed+" different files. Check the Openplanet log before retrying.";
    }
    print(resultText);
}
void Main() {
    if(IO::FileExists(IO::FromDataFolder("Plugins/TurboNativeSolo.op")) || IO::FolderExists(IO::FromDataFolder("Plugins/TurboNativeSolo"))){
        print("Remove the old TurboNativeSolo plugin and reload TurboDeloaded.");return;
    }
    deloadedActive=true;
    LoadInputs();
    for (uint i=0;i<inputs.Length;i++) if (inputs[i].host=="T") requiredFiles++;
    requestFile=IO::FromDataFolder("TurboDeloaded-615.request");
    readyFile=IO::FromDataFolder("TurboDeloaded-615.ready");
    while (true) {
        sleep(400);
        if (!runRequested && !IO::FileExists(requestFile)) continue;
        if (IO::FileExists(requestFile)) {
            if (IO::FileSize(requestFile)>16) { print("Unexpected request preserved."); return; }
            IO::File signal(requestFile,IO::FileMode::Read);
            string tag=signal.ReadToEnd().Trim();
            signal.Close();
            if (tag!="TD615") { print("Unexpected request preserved."); return; }
        }
        if (!TurboIdle()) continue;
        runRequested=false;
        showCollection=true;
        collecting=true;
        stopRequested=false;
        try { CollectMounted(); }
        catch { resultText="Setup paused. "+getExceptionInfo(); print(resultText); }
        collecting=false;
        while (!runRequested && IO::FileExists(requestFile)) sleep(400);
    }
}
void Render() {
    if (!showCollection || !TurboIdle()) return;
    if (UI::Begin("TurboDeloaded | Setup",showCollection)) {
        UI::TextWrapped(resultText);
        if (collecting && UI::Button("Pause")) stopRequested=true;
        if (!collecting && verifiedCount<requiredFiles && UI::Button("Resume")) runRequested=true;
    }
    UI::End();
}
void RenderMenu() {
    if (deloadedActive && TurboIdle() && UI::MenuItem("TurboDeloaded | Setup")) {
        showCollection=true;
        if (!collecting && verifiedCount<requiredFiles) runRequested=true;
    }
}
#endif

bool deloadedActive=false;
