"""Verify device architecture, embedded keyboard metadata and unsigned layout."""
import hashlib,json,plistlib,struct,sys,zipfile
from pathlib import Path

def verify(path):
    path=Path(path)
    with zipfile.ZipFile(path) as archive:
        app='Payload/Masri.app/'
        extension=app+'PlugIns/MasriKeyboard.appex/'
        names=set(archive.namelist())
        assert not any('/MasriTests.xctest/' in name for name in names),'Test bundle leaked into device IPA'
        assert not any(name.endswith('embedded.mobileprovision') for name in names),'Expected unsigned package without a signing profile'
        meta=plistlib.loads(archive.read(app+'Info.plist'))
        ext=plistlib.loads(archive.read(extension+'Info.plist'))
        assert meta['CFBundleIdentifier']+'.' in ext['CFBundleIdentifier'], 'Extension ID is not nested under parent'
        assert meta['CFBundleSupportedPlatforms']==['iPhoneOS'],'App is not a device build'
        for info in [meta,ext]:
            assert not info.get('NSAppTransportSecurity',{}).get('NSAllowsArbitraryLoads',False),'Arbitrary HTTP loads must be disabled'
            assert 'NSLocalNetworkUsageDescription' not in info,'Cloudflare IPA should not request Local Network access'
        declaration=ext['NSExtension']
        assert declaration['NSExtensionPointIdentifier']=='com.apple.keyboard-service'
        assert declaration['NSExtensionPrincipalClass'].endswith('.KeyboardViewController')
        attributes=declaration['NSExtensionAttributes']
        assert attributes['RequestsOpenAccess'] and attributes['IsASCIICapable']
        for folder,info in [(app,meta),(extension,ext)]:
            data=archive.read(folder+info['CFBundleExecutable'])
            magic,cpu,subtype,filetype,commands,command_bytes,flags,reserved=struct.unpack_from('<8I',data)
            assert magic==0xFEEDFACF and cpu==0x0100000C,'Executable is not thin ARM64 Mach-O'
            offset=32
            for _ in range(commands):
                command,size=struct.unpack_from('<2I',data,offset)
                assert command!=0x1D,'Executable unexpectedly has a code-signature command'
                assert size>=8;offset+=size
    return {'file':path.name,'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
            'app_id':meta['CFBundleIdentifier'],'extension_id':ext['CFBundleIdentifier'],
            'architecture':'arm64','unsigned':True,'keyboard_embedded':True,'full_access_requested':True,
            'arbitrary_http_loads_allowed':False,'local_network_permission_requested':False,
            'version':meta.get('CFBundleShortVersionString'),'build':meta.get('CFBundleVersion')}

if __name__=='__main__':print(json.dumps(verify(sys.argv[1]),indent=2))
