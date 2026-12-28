package com.willian.penaltipro;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.net.Uri;
import android.provider.Settings;
import androidx.core.content.FileProvider;
import java.io.File;

/** Chamado pelo GDScript (JavaClassWrapper) para atualizar o app. */
public class PenaltiUpdater {
    public static long versionCode(Activity a) {
        try {
            return a.getPackageManager().getPackageInfo(a.getPackageName(), 0).getLongVersionCode();
        } catch (Exception e) { return 0; }
    }

    public static boolean canInstall(Activity a) {
        return a.getPackageManager().canRequestPackageInstalls();
    }

    public static void askPermission(Activity a) {
        a.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:" + a.getPackageName())));
    }

    public static void cleanup(Activity a) {
        new File(a.getFilesDir(), "update.apk").delete();
    }

    public static String install(Activity a, String path) {
        try {
            File f = new File(path);
            PackageInfo info = a.getPackageManager().getPackageArchiveInfo(path, 0);
            if (info == null || !a.getPackageName().equals(info.packageName)) {
                f.delete();
                return "Arquivo baixado inválido.";
            }
            Uri uri = FileProvider.getUriForFile(a, a.getPackageName() + ".updates", f);
            Intent i = new Intent(Intent.ACTION_VIEW);
            i.setDataAndType(uri, "application/vnd.android.package-archive");
            i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            a.startActivity(i);
            return "";
        } catch (Exception e) {
            return "Erro ao instalar: " + e.getMessage();
        }
    }
}
