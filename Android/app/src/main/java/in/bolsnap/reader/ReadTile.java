package in.bolsnap.reader;

import android.app.PendingIntent;
import android.content.*;
import android.os.Build;
import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;

public final class ReadTile extends TileService {
    @Override public void onStartListening(){
        Tile t=getQsTile();
        if(t!=null){t.setState(Tile.STATE_INACTIVE);t.setSubtitle("Select area");t.updateTile();}
    }
    @Override public void onClick(){
        if(isLocked()){unlockAndRun(this::launch);return;}
        launch();
    }
    private void launch(){
        Intent i=CaptureActivity.request(this);
        if(Build.VERSION.SDK_INT>=34)startActivityAndCollapse(PendingIntent.getActivity(this,41,i,PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT));
        else startActivityAndCollapse(i);
    }
}
