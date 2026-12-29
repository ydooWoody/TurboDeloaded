#if MP4
// Only the user can start a change, from the station screen. No process control.
bool showSetup = false, restartNeeded = false, cancelJob = false;
int job = 0;
bool folderDenied=false, openingEntry=false, copyReady=false, autoCopyCheck=false;
string stagingRoot="", copyFrom="", copyInto="", copyArtRoot="", copyInstructionsText="";
bool waitingCollections=false, stockReady=false;
bool resumeStockPlan=false;
string planSource="", planRoot="", planTitle="", writeTarget="";
string neededCollections="", stockChecked="";
uint stockTicks=0;
string StockName(NamedInput@ item) {
    return item.path.Split("/")[1].Split(".")[0];
}
bool CollectionPresent(NamedInput@ item) {
    string file=FindExisting(opRoot+"Extract/GameData/",item.path);
    return file!="" && Sized(file,item.size) && Fingerprint(ReadPart(file,0,item.size),item.size)==item.digest;
}
// Sample only the four exact MP4 definitions while a title has its packs mounted.
// No title switching, title writes or game installation outside stations.
void CollectStockMenu() {
    string missing="";
    for (uint i=0;i<inputs.Length;i++) {
        NamedInput@ item=inputs[i];
        if (item.host!="M" || !neededCollections.Contains("|"+StockName(item)+"|")) continue;
        if (!CollectionPresent(item)) {
            RequestNamed(item);
            yield();
        }
        if (!CollectionPresent(item)) {
            missing+=(missing=="" ? "" : ", ")+StockName(item);
            auto fid=Fids::GetGame("GameData/"+item.path);
            string path=FindExisting(opRoot+"Extract/GameData/",item.path);
            print("MP4 "+item.path+" | "+(fid is null ? "unmounted" : "reported bytes "+fid.ByteSize)+" | "+(path=="" ? "no export" : "different export preserved"));
        }
    }
    if (missing=="" && useLagoon && !lagoonReady) CacheStockArt();
    stockReady=missing=="";
    statusLine=stockReady ? "MP4 files verified. Return to stations to finish automatically." :
        "Still needed: "+missing+". Open the matching TM² station and stay at its menu. No race required.";
    showSetup=true;
}
void CheckStockHandoff(CGameManiaPlanet@ app) {
    if (!waitingCollections || !Idle(app)) return;
    if (AtStations()) {
        stockChecked="";
        stockTicks=0;
        if (stockReady) {
            waitingCollections=false;
            RequestSetup(2);
            resumeStockPlan=true;
        }
        return;
    }
    if (stockReady || app.LoadedManiaTitle is null) return;
    string current=app.LoadedManiaTitle.TitleId;
    if (!StockTitle(current) || stockChecked==current) return;
    if (++stockTicks<8) return;
    stockChecked=current;
    stockTicks=0;
    try { CollectStockMenu(); }
    catch { statusLine="MP4 collection check stopped. "+getExceptionInfo();print(statusLine); }
}
string statusLine = "Install from your local copy of Turbo.";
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
    string stockNames="";
    neededCollections="|";
    string first="";
    for (uint i=0; i<entries.Length; i++) {
        Entry@ r=entries[i];
        r.useRule=false;
        Progress("Verifying resources",i+1,entries.Length);
        string dst=destRoot+r.path;
        r.upgrade=false;
        r.needed=!Exists(dst);
        if(!r.needed && !InstalledMatch(dst,r)){
            if((!owned.Contains("\n"+r.path+"\n") && PalmRoute(r)=="") || !IsPrior(dst,r))
                throw("Different existing file. Left unchanged: "+r.path);
            if(Exists(dst+".tns-part") || Exists(dst+".tns-063")) throw("Check previous backup: "+r.path);
            r.needed=true;
            r.upgrade=true;
        }
        if (r.needed) {
            if(!r.upgrade) CheckFree(dst);
            needed++;
            if (!SelectSource(r)) {
                if (r.inputId<0 || inputs[r.inputId].host!="T") noRule++;
                if (r.inputId>=0 && inputs[r.inputId].host=="M") {
                    string name=StockName(inputs[r.inputId]);
                    stockNames+=(stockNames=="" ? "" : ", ")+name;
                    neededCollections+=name+"|";
                }
                if (missing==0) first=r.path;
                if (r.inputId>=0 && (missing<3 || inputs[r.inputId].host!="T")) print("Turbo setup needs "+inputs[r.inputId].path+" for "+r.path);
                missing++;
            }
        }
        if (i%8==0 || r.bytes>524288 || r.upgrade) PauseWork();
    }
    if (missing!=0) {
        offerCollector=missing>noRule;
        if (!offerCollector && stockNames!="" && job==2) {
            planSource=gameRoot;
            planRoot=destRoot;
            planTitle=titleDest;
            waitingCollections=true;
            stockReady=false;
            stockChecked="";
            stockTicks=0;
            throw("Turbo files verified. Open the standard TrackMania² station, or an environment station for "+stockNames+". Stay at its menu until verified, then return to stations. No Turbo restart needed.");
        }
        if (!offerCollector) throw("MP4 could not verify "+missing+" local resources. First: "+first+". Check the Openplanet log for the source path.");
        throw(""+missing+" resources unavailable. See the Openplanet log for required local inputs. First missing: "+first+". No game files added.");
    }
    return needed;
}
// Walk up to an existing ancestor, then create one child at a time.
// Recursive folder creation fails on some Windows installations with slash paths.
void EnsureInstallFolder(const string &in directory) {
    string dir=directory.Replace("\\","/");
    if (dir.Length<3 || dir.SubStr(1,2)!=":/" || dir.Contains("..") || dir.Contains("//"))
        throw("Invalid installation folder: "+dir);
    if (IO::FolderExists(dir)) return;
    array<string> missing;
    while (!IO::FolderExists(dir)) {
        if (IO::FileExists(dir)) throw("A file blocks the required folder: "+dir);
        int slash=dir.LastIndexOf("/");
        if (slash<=2) throw("Missing game or user folder: "+dir);
        missing.InsertLast(dir);
        dir=dir.SubStr(0,slash);
    }
    for (int j=int(missing.Length)-1; j>=0; j--) {
        string child=missing[j];
        if (IO::FolderExists(child)) continue;
        string failure="";
        try { IO::CreateFolder(child.Replace("/","\\"),false); }
        catch { failure=getExceptionInfo(); }
        if (!IO::FolderExists(child)) {
            if (failure=="") failure="Windows did not create the folder.";
            folderDenied=destRoot!="" && (child+"/").StartsWith(destRoot);
            throw("Cannot create "+child+"\n"+failure);
        }
    }
}
void PrepareFolders() {
    string last="";
    for (uint i=0; i<entries.Length; i++) {
        Entry@ r=entries[i];
        if (!r.needed || r.upgrade) continue;
        string dir=destRoot+r.path.SubStr(0,r.path.LastIndexOf("/"));
        if (dir==last) continue;
        last=dir;
        Progress("Preparing MP4 folders",i+1,entries.Length);
        EnsureInstallFolder(dir);
        if (i%8==0) PauseWork();
    }
}
void BeginFile(const string &in path) {
    CheckFree(path);
    string dir=path.SubStr(0,path.LastIndexOf("/"));
    EnsureInstallFolder(dir);
    workFile=path+".tns-part";
}
void PublishFile(const string &in path, const string &in key) {
    if (Exists(path)) throw("Destination changed during setup: "+path);
    IO::Move(workFile,path);
    if (Exists(workFile) || !IO::FileExists(path)) throw("Could not finish writing "+path);
    workFile="";
    if (stagingRoot!="" && path.StartsWith(stagingRoot)) return;
    changes++;
    restartNeeded=true;
    IO::File log(receipt,IO::FileMode::Append);
    log.WriteLine(key);
    log.Close();
    owned+=key+"\n";
}
void InstallEntry(Entry@ r) {
    string path=(stagingRoot=="" ? destRoot : stagingRoot)+r.path;
    MemoryBuffer@ data=ReadyBytes(r);
    if (data is null) throw("Source changed: "+r.path);
    if(r.upgrade && stagingRoot==""){
        if(!IsPrior(path,r) || Exists(path+".tns-part") || Exists(path+".tns-063"))throw("Upgrade conflict: "+r.path);
        workFile=path+".tns-part";
    }else BeginFile(path);
    openingEntry=true;
    IO::File outFile(workFile,IO::FileMode::Write);
    openingEntry=false;
    outFile.Write(data);
    outFile.Close();
    @data=null;
    if (!InstalledMatch(workFile,r)) throw("Write verification failed: "+r.path);
    if(!r.upgrade || stagingRoot!=""){PublishFile(path,r.path);return;}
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
// A protected install may need Windows approval for just the final folder merge.
// Never elevate MP4, change permissions or log manual copies as plugin-owned.
string CopyNote() {
    return IO::FromStorageFolder("copy-618-"+Crypto::Sha256(IO::FromAppFolder("")+"|"+IO::FromUserGameFolder(""))+".txt");
}
string CopyFolder(uint id) {
    return Folder(IO::FromStorageFolder("Install-"+id));
}
string PendingFolder() {
    string note=ReadText(CopyNote()).Trim();
    if (note=="") return "";
    for (uint i=1;i<=99;i++) if (note=="TD618-"+i) return CopyFolder(i);
    return "";
}
void ShowCopy(const string &in parent, uint count) {
    copyFrom=parent.Replace("/","\\");
    copyInto=Folder(IO::FromAppFolder("")).Replace("/","\\");
    copyReady=true;
    showSetup=true;
    statusLine="MP4 needs a Windows file copy. "+count+" game files still to install.\n1. Close MP4. In File Explorer, copy the GameData folder from:\n"+
        parent.Replace("/","\\")+"\n2. Paste into:\n"+Folder(IO::FromAppFolder("")).Replace("/","\\")+
        "\nMerge folders, approve the copy if prompted and skip existing files.\n3. Reopen MP4 normally. Setup will verify the copy at stations.";
}
// Players upgrading after a stock station visit may have all four collections
// but only the first texture. Add the missing HUD files to this same copy.
void CheckCopyArt(CGameManiaPlanet@ app) {
    if (!Idle(app) || app.LoadedManiaTitle is null || !StockTitle(app.LoadedManiaTitle.TitleId)) return;
    if (++stockTicks<8) return;
    stagingRoot=copyArtRoot;
    copyArtRoot="";
    statusLine="Preparing MP4 HUD images. Stay at this menu.";
    bool ok=false;
    try { ok=StageStockArt(); }
    catch { print("Optional MP4 HUD: "+getExceptionInfo()); }
    stagingRoot="";
    statusLine=(ok ? "HUD images verified. " : "Optional HUD images unavailable. ")+copyInstructionsText;
    showSetup=true;
}
uint NextCopyId() {
    uint id=1;
    string parent="";
    for (;id<=99;id++) {
        parent=CopyFolder(id);
        if (parent=="") throw("Openplanet storage folder unavailable.");
        if (!Exists(parent.SubStr(0,parent.Length-1))) break;
    }
    if (id>99) throw("No free setup folder. Check Openplanet plugin storage.");
    return id;
}
void NewCopyFolder(const string &in parent) {
    string dir=parent.SubStr(0,parent.Length-1);
    writeTarget=dir;
    EnsureInstallFolder(dir.SubStr(0,dir.LastIndexOf("/")));
    if (Exists(dir)) throw("Setup folder already in use.");
    IO::CreateFolder(dir.Replace("/","\\"),false);
    if (!IO::FolderExists(dir)) throw("Could not create "+dir);
}
void RecordCopy(uint id, const string &in parent) {
    writeTarget=CopyNote();
    if (Exists(writeTarget) && PendingFolder()=="") throw("Unknown copy note preserved.");
    IO::File note(writeTarget,IO::FileMode::Write);
    note.WriteLine("TD618-"+id);
    note.Close();
    if (PendingFolder()!=parent) throw("Could not record the pending copy.");
    writeTarget="";
}
bool NeedsPalmCopy(bool denied) {
    for (uint i=1079;i<=1081;i++) {
        Entry@ r=entries[i];
        if (r.needed && r.upgrade && PalmRoute(r)!="" && (denied || !owned.Contains("\n"+r.path+"\n"))) return true;
    }
    return false;
}
// A manual install has no ownership receipt. The plugin never replaces these
// files itself. Only present individual names, with a verified backup for each.
void ShowPalms(const string &in parent) {
    string sub="Stadium/Media/Solid/DecoPalm/";
    string src=parent+"Palms/"+sub;
    string names="";
    uint n=0;
    for (uint i=1079;i<=1081;i++) {
        Entry@ r=entries[i];
        if (!r.needed || !r.upgrade) continue;
        string leaf=r.path.SubStr(sub.Length);
        if (PalmRoute(r)=="" || !IsPrior(destRoot+r.path,r) || !IsPrior(parent+"Backup/"+leaf,r) ||
            !IO::FileExists(src+leaf) || !InstalledMatch(src+leaf,r))
            throw("Palm files changed. Do not copy. Resume setup for a fresh check.");
        names+=leaf+"\n";
        n++;
    }
    if (n==0) throw("No verified palm update pending.");
    auto listed=IO::IndexFolder(src,false);
    for (uint i=0;i<listed.Length;i++) {
        string full=listed[i].Replace("\\","/");
        string leaf=full.SubStr(full.LastIndexOf("/")+1);
        bool recognized=false;
        for (uint j=1079;j<=1081;j++) {
            Entry@ r=entries[j];
            if (r.path==sub+leaf && IO::FileExists(src+leaf) && InstalledMatch(src+leaf,r)) recognized=true;
        }
        if (!recognized) throw("Unexpected file in palm update. Do not copy. Resume setup.");
    }
    copyReady=true;
    showSetup=true;
    copyFrom=src.Replace("/","\\");
    copyInto=(destRoot+sub).Replace("/","\\");
    statusLine="Stadium palm update. Backups verified.\nClose MP4. In Explorer copy only these files:\n"+names+
        "From "+copyFrom+"\nInto "+copyInto+"\nReplace only the listed files. Reopen MP4 normally to verify.\nBackups: "+parent.Replace("/","\\")+"Backup";
}
void StagePalms() {
    uint id=NextCopyId();
    string parent=CopyFolder(id);
    NewCopyFolder(parent);
    EnsureInstallFolder(parent+"Backup");
    stagingRoot=parent+"Palms/";
    for (uint i=1079;i<=1081;i++) {
        Entry@ r=entries[i];
        if (!r.needed || !r.upgrade) continue;
        if (PalmRoute(r)=="" || !IsPrior(destRoot+r.path,r)) throw("Palm source changed.");
        writeTarget=parent+"Backup/"+r.path.SubStr(r.path.LastIndexOf("/")+1);
        CheckFree(writeTarget);
        IO::Copy(destRoot+r.path,writeTarget);
        if (!IsPrior(writeTarget,r)) throw("Palm backup did not verify.");
        writeTarget=stagingRoot+r.path;
        InstallEntry(r);
        PauseWork();
    }
    stagingRoot="";
    ShowPalms(parent);
    RecordCopy(id,parent);
}
void StageCopy() {
    for (uint i=0;i<entries.Length;i++) {
        Entry@ r=entries[i];
        if (r.needed && r.upgrade) throw("Updating an earlier file requires a writable MP4 install. Existing files kept.");
    }
    uint id=NextCopyId();
    string parent=CopyFolder(id);
    NewCopyFolder(parent);
    stagingRoot=parent+"GameData/";
    uint staged=0;
    for (uint i=0;i<entries.Length;i++) {
        Entry@ r=entries[i];
        if (!r.needed) continue;
        CheckFree(destRoot+r.path);
        Progress("Preparing Windows copy",i+1,entries.Length);
        writeTarget=stagingRoot+r.path;
        InstallEntry(r);
        staged++;
        if (i%5==0 || r.bytes>524288) PauseWork();
    }
    if (staged==0) throw("No files to stage.");
    writeTarget=stagingRoot;
    bool artOK=StageStockArt();
    PauseWork();
    stagingRoot="";
    RecordCopy(id,parent);
    ShowCopy(parent,staged);
    if (!artOK) {
        stockTicks=0;
        copyArtRoot=parent+"GameData/";
        copyInstructionsText=statusLine;
        statusLine="For the MP4 HUD, open a standard TM² station now and wait for the check before copying.\n"+statusLine;
    }
}
void AddResources() {
    PrepareFolders();
    for (uint i=0; i<entries.Length; i++) {
        if (!entries[i].needed) continue;
        Progress("Adding resources",i+1,entries.Length);
        writeTarget=destRoot+entries[i].path;
        InstallEntry(entries[i]);
        entries[i].needed=false;
        if (i%5==0 || entries[i].bytes>524288) PauseWork();
    }
}
void Prepare(bool install) {
    bool continuing=install && resumeStockPlan && planSource!="" && planRoot==destRoot && planTitle==titleDest && IO::FileExists(planSource+"Packs/"+packName);
    resumeStockPlan=false;
    if (continuing) gameRoot=planSource;
    else FindSource();
    bool addTitle=!Exists(titleDest);
    if (addTitle) CheckFree(titleDest);
    else if (!CheckTitle(titleDest)) throw("Existing MP4 title differs. Left unchanged.");
    uint count=0;
    try {
        if (!continuing) count=InspectFiles();
        else {
            // The path plan survived a stock station visit. Verify the four
            // new sources only. ReadyBytes still verifies every write.
            for (uint i=0; i<entries.Length; i++) {
                Entry@ r=entries[i];
                string dst=destRoot+r.path;
                if (r.needed) {
                    if (!r.upgrade) CheckFree(dst);
                    if (r.inputId>=0 && inputs[r.inputId].host=="M" && !SelectSource(r))
                        throw("MP4 collection changed. Resume setup for "+r.path);
                    count++;
                } else if (!InstalledMatch(dst,r)) throw("Installed file changed. Resume setup for "+r.path);
                if (i%16==0 || r.bytes>524288) PauseWork();
            }
        }
    }
    catch {
        if (!install || !offerCollector) throw(getExceptionInfo());
        print(getExceptionInfo());
        EnableCollector();
        return;
    }
    if (count==0 && !addTitle) {
        statusLine="Original title and all 1,278 files verified on disk.";
        return;
    }
    if (autoCopyCheck && NeedsPalmCopy(true) && PendingFolder()!="" && IO::FolderExists(PendingFolder()+"Palms")) {
        ShowPalms(PendingFolder());
        return;
    }
    if (!addTitle && autoCopyCheck && count>0 && PendingFolder()!="" && IO::FolderExists(PendingFolder()+"GameData")) {
        ShowCopy(PendingFolder(),count);
        return;
    }
    if (!install) {
        statusLine="Ready to add "+count+" resources"+(addTitle ? " and the original title." : ". Existing title verified.");
        for(uint i=0;i<entries.Length;i++)if(entries[i].upgrade){statusLine="Ready to install or upgrade "+count+" resources. Prior files will be backed up.";break;}
        return;
    }
    if (NeedsPalmCopy(false)) { StagePalms(); return; }
    writeTarget=receipt;
    IO::File test(receipt,IO::FileMode::Append);
    test.Close();
    if (!IO::FileExists(receipt)) throw("Unable to create the installation receipt.");
    try { AddResources(); }
    catch {
        string problem=getExceptionInfo();
        if ((!folderDenied && !openingEntry) || cancelJob || !AtStations()) throw(problem);
        if (openingEntry && Exists(workFile)) throw(problem);
        openingEntry=false;
        workFile="";
        folderDenied=false;
        print("MP4 destination unavailable. Preparing a Windows copy. "+problem);
        if (NeedsPalmCopy(true)) { StagePalms(); return; }
        StageCopy();
    }
    string copyInstructions=copyReady ? statusLine : "";
    if (addTitle) {
        writeTarget=titleDest;
        InstallTitle();
    }
    writeTarget="";
    if (copyReady) statusLine=copyInstructions;
    else statusLine="Added and verified "+changes+" files. Setup complete.";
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
        if (job==3) {
            string resume=IO::FromStorageFolder("resume-615.txt");
            if (ReadText(resume).Trim()=="TD615") {
                IO::Delete(resume);
                string marker=homePath+"OpenplanetTurbo/TurboDeloaded-615.";
                if (ReadText(marker+"request").Trim()=="TD615") IO::Delete(marker+"request");
                if (ReadText(marker+"ready").Trim()=="TD615") IO::Delete(marker+"ready");
            }
            if (PendingFolder()!="") IO::Delete(CopyNote());
            RemoveCreated();
            RemoveStock();
        }
        else {
            Prepare(job==2);
            if (job==2 && !offerCollector && !copyReady) {
                if (PendingFolder()!="") IO::Delete(CopyNote());
                string ticket=IO::FromStorageFolder("resume-615.txt");
                if (ReadText(ticket).Trim()=="TD615") IO::Delete(ticket);
                string request=homePath+"OpenplanetTurbo/TurboDeloaded-615.request";
                if (ReadText(request).Trim()=="TD615") IO::Delete(request);
                string ready=homePath+"OpenplanetTurbo/TurboDeloaded-615.ready";
                if (ReadText(ready).Trim()=="TD615") IO::Delete(ready);
            }
        }
    } catch {
        copyReady=false;
        statusLine=getExceptionInfo();
        if (writeTarget!="") statusLine+="\nWhile writing "+writeTarget;
        if (changes>0) statusLine+=" "+changes+" changes recorded. Use setup to resume or remove.";
        if (openingEntry) workFile="";
        if (workFile!="") {
            try { if (IO::FileExists(workFile)) IO::Delete(workFile); }
            catch { print("Check partial file "+workFile); }
            workFile="";
        }
    }
    stagingRoot="";
    print("TurboDeloaded: "+statusLine);
    job=0;
}
void RequestSetup(int action) {
    if (job!=0) return;
    changes=0;
    autoCopyCheck=false;
    copyArtRoot="";
    copyReady=false;
    openingEntry=false;
    folderDenied=false;
    stagingRoot="";
    writeTarget="";
    resumeStockPlan=false;
    waitingCollections=false;
    offerCollector=false;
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
        if (job!=0 && detailLine!="") UI::TextWrapped(detailLine);
        if (restartNeeded && !copyReady) UI::TextWrapped("Restart MP4 normally before playing. No automatic relaunch.");
        UI::Separator();
        if (job!=0) {
            if (UI::Button("Stop after this file")) cancelJob=true;
        } else if (copyReady && AtStations()) {
            UI::InputText("From",copyFrom);
            UI::InputText("Into",copyInto);
            if (UI::Button("Check copy")) { RequestSetup(2); autoCopyCheck=true; }
            if (UI::CollapsingHeader("Repair")) {
                if (UI::Button("Prepare a new copy")) RequestSetup(2);
            }
        } else if (AtStations()) {
            UI::TextWrapped("Uses your installed Turbo files and Openplanet in both games. Setup adds the plugin to Turbo if needed, then verifies files before installing in MP4.");
            if (UI::Button("Install / Resume")) RequestSetup(2);
            if (UI::CollapsingHeader("Repair and removal")) {
                if (UI::Button("Check only")) RequestSetup(1);
                if (UI::Button("Remove unchanged files added by this plugin")) RequestSetup(3);
            }
        } else if (!waitingCollections) UI::Text("Return to the station screen to use setup.");
    }
    UI::End();
}
#endif
