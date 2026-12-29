#if MP4
// A separate user action at the station screen. Never run an installer or game.
bool offerCollector=false;
void EnableCollector() {
    if (!offerCollector || !AtStations()) throw("Run the installation check first.");
    string src=IO::FromDataFolder("Plugins/TurboDeloaded.op");
    string folder=homePath+"OpenplanetTurbo/Plugins/";
    string dst=folder+"TurboDeloaded.op";
    if(IO::FileExists(folder+"TurboNativeSolo.op") || IO::FolderExists(folder+"TurboNativeSolo"))throw("Remove the old TurboNativeSolo plugin from Turbo first.");
    bool found=false;
    for (uint i=0; i<candidates.Length; i++) {
        if (IO::FileExists(candidates[i]+"Openplanet.dll")) found=true;
    }
    if (!found || !IO::FolderExists(folder) || !IO::FileExists(homePath+"OpenplanetTurbo/Openplanet.h"))
        throw("Openplanet Turbo is not initialized. This plugin cannot run inside a stock Turbo process.");
    if (!IO::FileExists(src) || IO::FileSize(src)<65536 || IO::FileSize(src)>4000000)
        throw("Install the code-only plugin as TurboDeloaded.op.");
    uint size=uint(IO::FileSize(src));
    string sha=Fingerprint(ReadPart(src,0,size),size);
    if (sha=="") throw("Could not read the source plugin.");
    if (IO::FolderExists(folder+"TurboDeloaded")) throw("A different plugin folder exists. Left unchanged.");
    if (!Exists(dst)) {
        CheckFree(dst);
        workFile=dst+".tns-part";
        IO::Copy(src,workFile);
        if (!Sized(workFile,size) || Fingerprint(ReadPart(workFile,0,size),size)!=sha || Exists(dst))
            throw("The plugin copy could not be verified.");
        IO::Move(workFile,dst);
        workFile="";
    }
    if (!Sized(dst,size) || Fingerprint(ReadPart(dst,0,size),size)!=sha)
        throw("A different Turbo plugin is present. Left unchanged.");
    statusLine="Collector installed. Open Turbo normally and stay at its menu until collection finishes. Then resume setup here.";
    offerCollector=false;
}
#endif
