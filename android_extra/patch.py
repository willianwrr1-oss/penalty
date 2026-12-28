"""Aplica o atualizador no modelo de build Android do Godot."""
import pathlib, shutil
root = pathlib.Path('android/build'); extra = pathlib.Path('android_extra')
pkg = root / 'src/com/willian/penaltipro'; pkg.mkdir(parents=True, exist_ok=True)
for n in ('PenaltiUpdater.java', 'UpdateFileProvider.java'):
    shutil.copy(extra / n, pkg / n)
(root / 'res/xml').mkdir(parents=True, exist_ok=True)
shutil.copy(extra / 'pp_paths.xml', root / 'res/xml/pp_paths.xml')
man = root / 'AndroidManifest.xml'; s = man.read_text()
provider = '''<provider android:name="com.willian.penaltipro.UpdateFileProvider"
            android:authorities="${applicationId}.updates" android:exported="false"
            android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/pp_paths" />
        </provider>
    </application>'''
assert '</application>' in s, 'manifesto inesperado'
man.write_text(s.replace('</application>', provider, 1))
