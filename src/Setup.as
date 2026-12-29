#if MP4
// Only the user can start a change, from the station screen. No process control.
bool showSetup = false, restartNeeded = false, cancelJob = false;
int job = 0;
string statusLine = "Check your installation first.";
string detailLine = "";
string workFile = "";
string owned = "";
uint changes = 0;

bool AtStations() {
    auto app = cast<CGameManiaPlanet>(GetApp());
    return Idle(app) && app.ManiaPlanetScriptAPI.ActiveContext_MenuFrame=="FrameManiaPlanetMain";
}
void PauseWork() {
    yield();
    if (cancelJob || !AtStations()) throw("Stopped. Return to stations to resume setup or remove created files.");
}
void Progress(const string &in label, uint n, uint total) {
    statusLine = label+" "+n+" / "+total;
}
bool CheckTitle(const string &in path) {
    PauseWork();
    // Callers already checked presence. Verify by reading the stream once.
    IO::File input(path,IO::FileMode::Read);
    if (input.Size()!=packBytes) { input.Close(); return false; }
    PauseWork();
    for (uint i=0; i<packHashes.Length; i++) {
        Progress("Checking title",i+1,packHashes.Length);
        uint start = i*sliceBytes;
        uint count = packBytes-start;
        if (count>sliceBytes) count=sliceBytes;
        if (Fingerprint(input.Read(count),count)!=packHashes[i]) { input.Close(); return false; }
        PauseWork();
    }
    input.Close();
    return true;
}
void FindSource() {
    for (uint c=0; c<candidates.Length; c++) {
        string root=candidates[c];
        detailLine=root;
        if (!CheckTitle(root+"Packs/"+packName)) continue;
        bool ok=true;
        for (uint i=0; i<entries.Length; i++) {
            Entry@ r=entries[i];
            if (r.offset==0) continue;
            Progress("Checking item archives",i+1,entries.Length);
            if (!MatchPart(root+"Packs/"+r.from,r)) { ok=false; break; }
            if (i%4==0 || r.bytes>524288) PauseWork();
        }
        if (ok) { gameRoot=root; return; }
    }
    throw("No matching Turbo installation. Set the Steam or Ubisoft game folder in plugin settings.");
}
bool Exists(const string &in path) {
    return IO::FileExists(path) || IO::FolderExists(path);
}
void CheckFree(const string &in path) {
    if (Exists(path) || Exists(path+".tns-part")) throw("Occupied path. Left unchanged: "+path);
}
uint InspectFiles() {
    uint missing=0, needed=0;
    uint noRule=0;
    string first="";
    for (uint i=0; i<entries.Length; i++) {
        Entry@ r=entries[i];
        r.useRule=false;
        Progress("Verifying resources",i+1,entries.Length);
        string dst=destRoot+r.path;
        r.upgrade=false;
        r.needed=!Exists(dst);
        if(!r.needed && !InstalledMatch(dst,r)){
            if(!owned.Contains("\n"+r.path+"\n") || !IsPrior(dst,r))
                throw("Different existing file. Left unchanged: "+r.path);
            if(Exists(dst+".tns-part") || Exists(dst+".tns-063")) throw("Check previous backup: "+r.path);
            r.needed=true;
            r.upgrade=true;
        }
        if (r.needed) {
            if(!r.upgrade) CheckFree(dst);
            needed++;
            if (!SelectSource(r)) {
                if (r.inputId<0) noRule++;
                if (missing==0) first=r.path;
                if (r.inputId>=0) print("Turbo setup needs "+inputs[r.inputId].path+" for "+r.path);
                missing++;
            }
        }
        if (i%8==0 || r.bytes>524288) PauseWork();
    }
    if (missing!=0) {
        offerCollector=missing>noRule;
        throw(""+missing+" resources unavailable. See the Openplanet log for required local inputs. First missing: "+first+". No game files added.");
    }
    return needed;
}
void BeginFile(const string &in path) {
    CheckFree(path);
    string dir=path.SubStr(0,path.LastIndexOf("/"));
    if (!IO::FolderExists(dir)) IO::CreateFolder(dir,true);
    workFile=path+".tns-part";
}
void PublishFile(const string &in path, const string &in key) {
    if (Exists(path)) throw("Destination changed during setup: "+path);
    IO::Move(workFile,path);
    if (Exists(workFile) || !IO::FileExists(path)) throw("Could not finish writing "+path);
    workFile="";
    changes++;
    restartNeeded=true;
    IO::File log(receipt,IO::FileMode::Append);
    log.WriteLine(key);
    log.Close();
    owned+=key+"\n";
}
void InstallEntry(Entry@ r) {
    string path=destRoot+r.path;
    MemoryBuffer@ data=ReadyBytes(r);
    if (data is null) throw("Source changed: "+r.path);
    if(r.upgrade){
        if(!IsPrior(path,r) || Exists(path+".tns-part") || Exists(path+".tns-063"))throw("Upgrade conflict: "+r.path);
        workFile=path+".tns-part";
    }else BeginFile(path);
    IO::File outFile(workFile,IO::FileMode::Write);
    outFile.Write(data);
    outFile.Close();
    @data=null;
    if (!InstalledMatch(workFile,r)) throw("Write verification failed: "+r.path);
    if(!r.upgrade){PublishFile(path,r.path);return;}
    // Only the version recorded in our receipt can be migrated. Preserve it
    // alongside the new file. Never proceed if another writer won the race.
    string save=path+".tns-063";
    if(!IsPrior(path,r) || Exists(save))throw("File changed: "+r.path);
    IO::Move(path,save);
    try {
        if(Exists(path) || !IsPrior(save,r))throw("Backup check failed: "+r.path);
        IO::Move(workFile,path);
        if(!InstalledMatch(path,r))throw("Upgrade check failed: "+r.path);
    } catch {
        if(!Exists(path) && IsPrior(save,r)) IO::Move(save,path);
        throw("Upgrade stopped. Check "+r.path+" and its .tns-063 backup.");
    }
    workFile="";
    changes++;
    restartNeeded=true;
}
void InstallTitle() {
    BeginFile(titleDest);
    IO::File input(gameRoot+"Packs/"+packName,IO::FileMode::Read);
    IO::File outFile(workFile,IO::FileMode::Write);
    for (uint i=0; i<packHashes.Length; i++) {
        uint start=i*sliceBytes;
        uint count=packBytes-start;
        if (count>sliceBytes) count=sliceBytes;
        Progress("Copying original title",i+1,packHashes.Length);
        MemoryBuffer@ data=input.Read(count);
        if (Fingerprint(data,count)!=packHashes[i]) throw("Source title changed.");
        outFile.Write(data);
        PauseWork();
    }
    input.Close();
    outFile.Close();
    if (!CheckTitle(workFile)) throw("Copied title did not verify.");
    PublishFile(titleDest,packName);
}
void Prepare(bool install) {
    FindSource();
    bool addTitle=!Exists(titleDest);
    if (addTitle) CheckFree(titleDest);
    else if (!CheckTitle(titleDest)) throw("Existing MP4 title differs. Left unchanged.");
    // A missing collector export need not prevent installing the original title.
    // Conflicts, cancellation and failed verification must still stop all writes.
    uint count=0;
    string pendingMessage="";
    try { count=InspectFiles(); }
    catch {
        if(!install || !addTitle || !offerCollector) throw(getExceptionInfo());
        pendingMessage=getExceptionInfo();
    }
    if(pendingMessage!=""){
        IO::File record(receipt,IO::FileMode::Append);
        record.Close();
        if(!IO::FileExists(receipt))throw("Unable to create the installation receipt.");
        InstallTitle();
        statusLine="Original title verified and added to MP4 Packs. "+pendingMessage.Replace("No game files added.","Collect assets and resume before playing.");
        return;
    }
    if (count==0 && !addTitle) {
        statusLine="Original title and all 1,278 files verified on disk.";
        return;
    }
    if (!install) {
        statusLine="Ready to add "+count+" resources"+(addTitle ? " and the original title." : ". Existing title verified.");
        for(uint i=0;i<entries.Length;i++)if(entries[i].upgrade){statusLine="Ready to install or upgrade "+count+" resources. Prior files will be backed up.";break;}
        return;
    }
    IO::File test(receipt,IO::FileMode::Append);
    test.Close();
    if (!IO::FileExists(receipt)) throw("Unable to create the installation receipt.");
    for (uint i=0; i<entries.Length; i++) {
        if (!entries[i].needed) continue;
        Progress("Adding resources",i+1,entries.Length);
        InstallEntry(entries[i]);
        if (i%5==0 || entries[i].bytes>524288) PauseWork();
    }
    if (addTitle) InstallTitle();
    statusLine="Added and verified "+changes+" files. Use your next normal MP4 start.";
}
void RemoveCreated() {
    if (owned.Trim()=="") { statusLine="No files recorded for this MP4 installation."; return; }
    // Never interpret receipt contents as arbitrary paths.
    uint kept=0;
    for (uint i=0; i<entries.Length; i++) {
        Entry@ r=entries[i];
        if (!owned.Contains("\n"+r.path+"\n")) continue;
        string path=destRoot+r.path;
        Progress("Removing unchanged files",i+1,entries.Length);
        if (Exists(path)) {
            if (InstalledMatch(path,r)) {
                IO::Delete(path);
                if (Exists(path)) throw("Could not remove "+r.path);
                changes++;
                restartNeeded=true;
            } else { kept++; print("Preserved modified file: "+r.path); }
        }
        if (i%8==0 || r.bytes>524288) PauseWork();
    }
    if (owned.Contains("\n"+packName+"\n") && Exists(titleDest)) {
        if (CheckTitle(titleDest)) {
            IO::Delete(titleDest);
            if (Exists(titleDest)) throw("Could not remove the plugin-created title copy.");
            changes++;
            restartNeeded=true;
        } else kept++;
    }
    IO::Delete(receipt);
    statusLine="Removed "+changes+" files. Preserved "+kept+" changed files.";
}
void RunSetup() {
    try {
        if (!AtStations()) throw("Open setup at MP4 stations.");
        Locate();
        owned="\n"+ReadText(receipt).Replace("\r","")+"\n";
        if (job==4) EnableCollector();
        else if (job==3) { RemoveCreated(); RemoveStock(); }
        else Prepare(job==2);
    } catch {
        statusLine=getExceptionInfo();
        if (changes>0) statusLine+=" "+changes+" changes recorded. Use setup to resume or remove.";
        if (workFile!="") {
            try { if (IO::FileExists(workFile)) IO::Delete(workFile); }
            catch { print("Check partial file "+workFile); }
            workFile="";
        }
    }
    print("TurboDeloaded: "+statusLine);
    job=0;
}
void RequestSetup(int action) {
    if (job!=0) return;
    changes=0;
    if (action!=4) offerCollector=false;
    cancelJob=false;
    detailLine="";
    statusLine="Starting checks...";
    job=action;
}
void RenderInterface() {
    if (!showSetup) return;
    if (UI::Begin("TurboDeloaded",showSetup)) {
        UI::Text("Steam and Ubisoft Connect    |    200 original maps");
        UI::Separator();
        UI::TextWrapped(statusLine);
        if(useLagoon) UI::TextWrapped(lagoonReady ? "MP4 Single Map UI verified." : "The default race UI is used until matching MP4 files are available. Open a standard TM² station to retry.");
        if (detailLine!="") UI::TextWrapped(detailLine);
        if (restartNeeded) UI::TextWrapped("Restart MP4 normally before playing. No automatic relaunch.");
        UI::Separator();
        if (job!=0) {
            if (UI::Button("Stop after this file")) cancelJob=true;
        } else if (AtStations()) {
            UI::TextWrapped("Setup uses shared MP4 GameData and user Packs. Only verified files created by this plugin can be upgraded. Their backups end in .tns-063. Other files are preserved.");
            UI::TextWrapped("Code only. Verify your local files first. Keep Turbo installed. This plugin builds the compatibility files locally. Normal online behavior applies.");
            if (UI::Button("Check only")) RequestSetup(1);
            UI::SameLine();
            if (UI::Button("Install title and assets / Resume")) RequestSetup(2);
            UI::TextWrapped("Adds the original Turbo title to MP4 Packs even if assets still need collecting. Existing titles are never replaced.");
            if (offerCollector) {
                UI::Separator();
                UI::TextWrapped("Openplanet Turbo is required. This copies the same plugin to its Plugins folder. On your next normal Turbo launch it will verify 1,016 named inputs at the menu. Then return here and resume setup.");
                if (UI::Button("Install this plugin in Openplanet Turbo")) RequestSetup(4);
                UI::Separator();
            }
            if (UI::Button("Remove unchanged files added by this plugin")) RequestSetup(3);
        } else UI::Text("Return to the station screen to use setup.");
    }
    UI::End();
}
#endif
