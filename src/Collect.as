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
    if (fid is null || (fid.ByteSize==0 && spec.size>=1024)) return false;
    string actual=Fids::GetFullPath(fid).Replace("\\","/");
    if (actual.ToLower()!=expected.ToLower() || !actual.EndsWith("/"+string(fid.FileName))) return false;
    return Fids::Extract(fid,false);
}

#if TURBO
bool collecting=false, stopRequested=false, autoPending=false;
bool showCollection=false;
bool retryOnReturn=false;
uint idleTicks=0;
string completed;
string resultText="Collect verified MP4 inputs from this menu";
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
void CollectMounted() {
    uint ok=0, blocked=0, missing=0;
    string root=IO::FromDataFolder("Extract/GameData/");
    for (uint i=0; i<inputs.Length; i++) {
        NamedInput@ spec=inputs[i];
        if (spec.host!="T") continue;
        if (!TurboIdle() || stopRequested) break;
        if (spec.verified) { ok++; continue; }
        string file=FindExisting(root,spec.path);
        if (file=="") {
            RequestNamed(spec);
            file=FindExisting(root,spec.path);
        }
        if (file=="") missing++;
        else if (ValidExport(file,spec)) { spec.verified=true; ok++; }
        else { blocked++; print("Unrecognized export preserved: "+spec.path); }
        resultText="Checked "+(ok+missing+blocked)+" / 1016";
        sleep(50);
    }
    resultText="Verified "+ok+" / 1016. Unavailable "+missing+". Different "+blocked;
    if (ok==1016) {
        resultText="Verified 1016 / 1016. Resume setup in MP4.";
        if (!IO::FileExists(completed)) {
            IO::File stamp(completed,IO::FileMode::Write);
            stamp.WriteLine("1016");
            stamp.Close();
        }
    } else if (stopRequested) resultText+=". Stopped.";
    else if (!TurboIdle()) autoPending=true;
    else if (missing>0) {
        retryOnReturn=true;
        resultText+=". Missing files will be checked again after returning from a map.";
    }
    print(resultText);
}
void Main() {
    if(IO::FileExists(IO::FromDataFolder("Plugins/TurboNativeSolo.op")) || IO::FolderExists(IO::FromDataFolder("Plugins/TurboNativeSolo"))){
        print("Remove the old TurboNativeSolo plugin and reload TurboDeloaded.");return;
    }
    deloadedActive=true;
    LoadInputs();
    completed=IO::FromStorageFolder("verified-1016-v0612.txt");
    autoPending=!IO::FileExists(completed);
    while (true) {
        sleep(300);
        if (!TurboIdle()) {
            auto app=cast<CGameManiaPlanet>(GetApp());
            if (retryOnReturn && app !is null && app.CurrentPlayground !is null) autoPending=true;
            idleTicks=0;
            continue;
        }
        if (autoPending && !collecting && ++idleTicks>=20) {
            collecting=true;
            stopRequested=false;
        }
        if (!collecting) continue;
        autoPending=false;
        retryOnReturn=false;
        showCollection=true;
        try { CollectMounted(); }
        catch { resultText=getExceptionInfo(); print(resultText); }
        collecting=false;
    }
}
void Render() {
    if (!showCollection || !TurboIdle()) return;
    if (UI::Begin("TurboDeloaded | First setup",showCollection)) {
        UI::TextWrapped(resultText);
        if (collecting && UI::Button("Pause collection")) stopRequested=true;
    }
    UI::End();
}
void RenderMenu() {
    if(!deloadedActive)return;
    if (!TurboIdle()) return;
    if (!UI::BeginMenu("TurboDeloaded | Local resources")) return;
    UI::Text("Standard exports only. Existing files stay intact.");
    UI::Text("Remain in the menu while files are verified.");
    if (UI::MenuItem(resultText)) {
        if (collecting) stopRequested=true;
        else { stopRequested=false; collecting=true; }
    }
    UI::EndMenu();
}
#endif

bool deloadedActive=false;
