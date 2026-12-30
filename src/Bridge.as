#if MP4
// Installation is initiated at stations. Never start or stop either game.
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
    bool prior623=Sized(dst,427065) && Fingerprint(ReadPart(dst,0,427065),427065)=="ef93cb0654a22dda6ab7b53640fbe938d3ef05419e60edb4421347115d9830b9";
    bool prior622=Sized(dst,425835) && Fingerprint(ReadPart(dst,0,425835),425835)=="5d44acd6f320d4bfbb56bcadaaa2d26a54ab27328f3d3a3e5be0bf193791c2d7";
    bool prior621=Sized(dst,424611) && Fingerprint(ReadPart(dst,0,424611),424611)=="390b3d54d0392fb35088a364cb4380af06de45989b5c4d087923d6bf1d6887db";
    bool prior620=Sized(dst,330789) && Fingerprint(ReadPart(dst,0,330789),330789)=="898d07709592c03d5a57cbdfe5f10e97652e5a26e0685dcecf773f52c0a1d0fa";
    bool prior619=Sized(dst,325366) && Fingerprint(ReadPart(dst,0,325366),325366)=="37ba1cc466f1464285d3d57d87402f7ed43e76514eab1cda81bcbeb03b819e8e";
    bool prior618=Sized(dst,323203) && Fingerprint(ReadPart(dst,0,323203),323203)=="8aa82eb40458be82dde3bf26fb3fc4d2ed604e6fa6b5f39711a07776d9a551e9";
    bool prior617=Sized(dst,321345) && Fingerprint(ReadPart(dst,0,321345),321345)=="91138c8605f996eac719b687032f585318ea58f2aa59bd02069f6c0f388de258";
    bool prior616=Sized(dst,320474) && Fingerprint(ReadPart(dst,0,320474),320474)=="8faacaf483ecb5a1227178e9888f6bf3566699b6a6e430381e56470920a509f1";
    bool prior615=Sized(dst,319359) && Fingerprint(ReadPart(dst,0,319359),319359)=="7d3c816bbbea724e3f1a37b4382a4a7dce4bf1d78eb9be79369657519369c35d";
    bool previous=prior623 || prior622 || prior621 || prior620 || prior619 || prior618 || prior617 || prior616 || prior615 || Sized(dst,319088) && Fingerprint(ReadPart(dst,0,319088),319088)=="656b416da158a3cd970d66b7e9d1d08b4ddfb239229099f885bf0a0459f67807";
    string backup=dst+(prior623 ? ".backup-0623-preview" : prior622 ? ".backup-0622" : prior621 ? ".backup-0621" : prior620 ? ".backup-0620" : prior619 ? ".backup-0619" : prior618 ? ".backup-0618" : prior617 ? ".backup-0617" : prior616 ? ".backup-0616" : prior615 ? ".backup-0615" : ".backup-0614");
    if (previous) CheckFree(backup);
    if (!Exists(dst) || previous) {
        if (!previous) CheckFree(dst);
        if (Exists(dst+".tns-part")) throw("Plugin staging file already exists.");
        workFile=dst+".tns-part";
        IO::Copy(src,workFile);
        if (!Sized(workFile,size) || Fingerprint(ReadPart(workFile,0,size),size)!=sha || (!previous && Exists(dst)))
            throw("The plugin copy could not be verified.");
        if (previous) {
            if (prior615 && Fingerprint(ReadPart(dst,0,319359),319359)!="7d3c816bbbea724e3f1a37b4382a4a7dce4bf1d78eb9be79369657519369c35d") throw("Turbo plugin changed during setup.");
            if (prior616 && Fingerprint(ReadPart(dst,0,320474),320474)!="8faacaf483ecb5a1227178e9888f6bf3566699b6a6e430381e56470920a509f1") throw("Turbo plugin changed during setup.");
            if (prior617 && Fingerprint(ReadPart(dst,0,321345),321345)!="91138c8605f996eac719b687032f585318ea58f2aa59bd02069f6c0f388de258") throw("Turbo plugin changed during setup.");
            if (prior618 && Fingerprint(ReadPart(dst,0,323203),323203)!="8aa82eb40458be82dde3bf26fb3fc4d2ed604e6fa6b5f39711a07776d9a551e9") throw("Turbo plugin changed during setup.");
            if (prior619 && Fingerprint(ReadPart(dst,0,325366),325366)!="37ba1cc466f1464285d3d57d87402f7ed43e76514eab1cda81bcbeb03b819e8e") throw("Turbo plugin changed during setup.");
            if (prior623 && Fingerprint(ReadPart(dst,0,427065),427065)!="ef93cb0654a22dda6ab7b53640fbe938d3ef05419e60edb4421347115d9830b9") throw("Turbo plugin changed during setup.");
            if (prior622 && Fingerprint(ReadPart(dst,0,425835),425835)!="5d44acd6f320d4bfbb56bcadaaa2d26a54ab27328f3d3a3e5be0bf193791c2d7") throw("Turbo plugin changed during setup.");
            if (prior621 && Fingerprint(ReadPart(dst,0,424611),424611)!="390b3d54d0392fb35088a364cb4380af06de45989b5c4d087923d6bf1d6887db") throw("Turbo plugin changed during setup.");
            if (prior620 && Fingerprint(ReadPart(dst,0,330789),330789)!="898d07709592c03d5a57cbdfe5f10e97652e5a26e0685dcecf773f52c0a1d0fa") throw("Turbo plugin changed during setup.");
            if (!prior620 && !prior619 && !prior618 && !prior617 && !prior616 && !prior615 && Fingerprint(ReadPart(dst,0,319088),319088)!="656b416da158a3cd970d66b7e9d1d08b4ddfb239229099f885bf0a0459f67807") throw("Turbo plugin changed during setup.");
            IO::Move(dst,backup);
        }
        try { IO::Move(workFile,dst); }
        catch {
            if (previous && !Exists(dst) && Exists(backup)) IO::Move(backup,dst);
            throw(getExceptionInfo());
        }
        workFile="";
    }
    if (!Sized(dst,size) || Fingerprint(ReadPart(dst,0,size),size)!=sha)
        throw("A different Turbo plugin is present. Left unchanged.");
    string ticket=IO::FromStorageFolder("resume-615.txt");
    if (!Exists(ticket)) {
        IO::File intent(ticket,IO::FileMode::Write);
        intent.WriteLine("TD615");
        intent.Close();
    }
    if (ReadText(ticket).Trim()!="TD615") throw("Cannot confirm setup request.");
    string request=homePath+"OpenplanetTurbo/TurboDeloaded-615.request";
    string ready=homePath+"OpenplanetTurbo/TurboDeloaded-615.ready";
    if (Exists(ready)) {
        if (ReadText(ready).Trim()!="TD615") throw("Unknown completion file preserved.");
        IO::Delete(ready);
    }
    if (!Exists(request)) {
        IO::File signal(request,IO::FileMode::Write);
        signal.WriteLine("TD615");
        signal.Close();
    }
    if (ReadText(request).Trim()!="TD615") throw("Could not verify the Turbo setup request.");
    statusLine="Launch Turbo once. Stay at Insert Coin until all files are verified, then return to MP4 stations. Setup resumes automatically.";
}
#endif
