package in.bolsnap.reader;

import android.app.*;
import android.app.StatusBarManager;
import android.content.*;
import android.content.pm.PackageManager;
import android.content.res.ColorStateList;
import android.graphics.*;
import android.graphics.drawable.*;
import android.net.Uri;
import android.os.*;
import android.text.*;
import android.view.*;
import android.widget.*;
import java.util.*;

public final class MainActivity extends Activity {
    static final int INK=0xff2a253c, MUTED=0xff656174, GREEN=0xff156c54, PAPER=0xfff8f7f4, WHITE=Color.WHITE, APRICOT=0xffffab78;
    ReadSnap app;EditText editor;TextView play,voice,rate,note,count,stop,quickButton;ProgressBar progress;boolean rendering;
    final Runnable refresh=this::render;
    static final float[] RATES={.7f,.8f,.9f,1f,1.1f,1.2f,1.3f,1.5f,1.8f,2f};
    int dp(float v){return Math.round(v*getResources().getDisplayMetrics().density);}
    LinearLayout box(int dir){LinearLayout v=new LinearLayout(this);v.setOrientation(dir);if(dir==0)v.setGravity(Gravity.CENTER_VERTICAL);return v;}
    LinearLayout row(){return box(0);}LinearLayout col(){return box(1);}
    void pad(View v,int x,int y){v.setPadding(dp(x),dp(y),dp(x),dp(y));}
    void add(LinearLayout v,View child,int w,int h,float weight){
        v.addView(child,new LinearLayout.LayoutParams(w>0?dp(w):w,h>0?dp(h):h,weight));
    }
    void space(LinearLayout v,int n){add(v,new Space(this),n,n,0);}
    void divider(LinearLayout v){View l=new View(this);l.setBackgroundColor(0xffeae8ed);v.addView(l,new LinearLayout.LayoutParams(-1,dp(1)));}
    GradientDrawable panel(int color,int radius){
        GradientDrawable g=new GradientDrawable();g.setColor(color);g.setCornerRadius(dp(radius));
        if(color==WHITE)g.setStroke(dp(1),0xffe3dfe6);return g;
    }
    TextView label(String s,int size,int color,boolean bold){
        TextView t=new TextView(this);t.setText(s);t.setTextSize(size);t.setTextColor(color);
        t.setTypeface(Typeface.create(bold?"sans-serif-medium":"sans-serif",Typeface.NORMAL));t.setIncludeFontPadding(true);
        return t;
    }
    TextView button(String s,int color,int bg,View.OnClickListener click){
        TextView v=label(s,14,color,true);v.setGravity(Gravity.CENTER);v.setMinHeight(dp(44));pad(v,9,7);
        v.setOnClickListener(click);v.setFocusable(true);v.setBackground(new RippleDrawable(ColorStateList.valueOf(0x28aa928a),panel(bg,13),panel(INK,13)));
        return v;
    }
    Switch toggle(String name,String key){
        Switch sw=new Switch(this);sw.setText(name);sw.setTextSize(14);sw.setTextColor(INK);sw.setMinHeight(dp(49));
        sw.setChecked(app.option(key));sw.setSwitchPadding(dp(3));
        sw.setOnCheckedChangeListener((v,on)->app.prefs.edit().putBoolean(key,on).apply());return sw;
    }
    @Override protected void onCreate(Bundle state){
        super.onCreate(state);app=ReadSnap.of(this);app.warm();
        ScrollView scroll=new ScrollView(this);scroll.setFillViewport(true);scroll.setBackgroundColor(PAPER);
        scroll.setOnApplyWindowInsetsListener((v,in)->{
            int extra=Math.max(0,(getResources().getDisplayMetrics().widthPixels-dp(590))/2);
            v.setPadding(extra+in.getSystemWindowInsetLeft(),in.getSystemWindowInsetTop(),extra+in.getSystemWindowInsetRight(),in.getSystemWindowInsetBottom());
            return in;
        });
        if(Build.VERSION.SDK_INT>=30)getWindow().setDecorFitsSystemWindows(false);
        else scroll.setFitsSystemWindows(true);
        LinearLayout page=col();pad(page,16,12);scroll.addView(page,new ScrollView.LayoutParams(-1,-2));
        LinearLayout header=row();ImageView icon=new ImageView(this);icon.setImageResource(R.drawable.bolsnap);add(header,icon,46,46,0);
        space(header,4);TextView title=label("ReadSnap",21,INK,true);title.setTypeface(Typeface.DEFAULT_BOLD);
        add(header,title,0,-2,1);
        header.addView(button("Open image",INK,0,v->openImage()));
        TextView settings=button("⚙",INK,0,v->settings());settings.setTextSize(24);settings.setContentDescription("Settings");add(header,settings,44,-2,0);
        page.addView(header);space(page,15);
        LinearLayout card=col();card.setBackground(panel(WHITE,22));card.setClipToOutline(true);
        LinearLayout hero=row();GradientDrawable gradient=new GradientDrawable(GradientDrawable.Orientation.LEFT_RIGHT,new int[]{INK,0xff423858});
        int r=dp(22);gradient.setCornerRadii(new float[]{r,r,r,r,0,0,0,0});hero.setBackground(gradient);hero.setPadding(dp(19),dp(20),dp(12),dp(20));
        LinearLayout intro=col();
        TextView heading=label("Read from\nscreen",26,WHITE,true);heading.setTypeface(Typeface.DEFAULT_BOLD);heading.setLineSpacing(0,.98f);intro.addView(heading);space(intro,16);
        TextView pick=button("Select area   ↗",INK,APRICOT,v->capture());pick.setTextSize(16);pad(pick,16,10);
        intro.addView(pick);add(hero,intro,0,-2,1.18f);add(hero,new Wave(this),0,124,1);card.addView(hero);
        LinearLayout options=row();pad(options,14,4);add(options,toggle("Auto-speak","speak"),0,-2,1);space(options,16);add(options,toggle("Auto-copy","copy"),0,-2,1);card.addView(options);
        page.addView(card);space(page,6);
        LinearLayout tip=row();pad(tip,5,4);
        TextView helper=label("Read over any app\nAdd ReadSnap to Quick Settings",13,MUTED,false);
        add(tip,helper,0,-2,1);tip.addView(button("Add tile  +",GREEN,0x160e7659,v->tile()));
        page.addView(tip);space(page,7);
        LinearLayout reader=col();reader.setBackground(panel(WHITE,21));
        LinearLayout toolbar=row();pad(toolbar,12,4);TextView readerTitle=label("Reader",18,INK,true);pad(readerTitle,4,0);add(toolbar,readerTitle,0,-2,1);
        toolbar.addView(button("Paste",GREEN,0,v->paste()));toolbar.addView(button("Copy",INK,0,v->app.copy()));
        toolbar.addView(button("Clear",MUTED,0,v->{app.stop();editor.setText("");app.message("");}));reader.addView(toolbar);divider(reader);
        editor=new EditText(this);editor.setSaveEnabled(false);editor.setBackgroundColor(0);editor.setTextSize(17);editor.setTextColor(INK);editor.setHintTextColor(0xff837e8e);
        editor.setHint("Circle text on screen, open an image, or paste Hindi, English or Hinglish here.");
        editor.setGravity(Gravity.START|Gravity.TOP);editor.setMinLines(4);editor.setMaxLines(8);editor.setLineSpacing(dp(3),1);pad(editor,17,14);
        editor.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_FLAG_MULTI_LINE|InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        editor.setVerticalScrollBarEnabled(true);editor.setOnTouchListener((v,e)->{if(v.canScrollVertically(-1)||v.canScrollVertically(1))v.getParent().requestDisallowInterceptTouchEvent(e.getActionMasked()!=MotionEvent.ACTION_UP);return false;});
        editor.addTextChangedListener(new TextWatcher(){
            public void beforeTextChanged(CharSequence x,int a,int b,int c){}
            public void onTextChanged(CharSequence x,int a,int b,int c){}
            public void afterTextChanged(Editable e){
                if(!rendering){app.text=e.toString();app.rawLines=app.text;app.stop();app.status="";render();}
            }
        });
        reader.addView(editor,new LinearLayout.LayoutParams(-1,-2));
        LinearLayout stats=row();pad(stats,17,8);count=label("0 words",12,MUTED,false);stats.addView(count);space(stats,10);
        note=label("",12,GREEN,true);note.setGravity(Gravity.END);add(stats,note,0,-2,1);reader.addView(stats);
        progress=new ProgressBar(this,null,android.R.attr.progressBarStyleHorizontal);progress.setMax(100);progress.setProgressTintList(ColorStateList.valueOf(0xffff8a58));add(reader,progress,-1,3,0);
        LinearLayout player=row();pad(player,12,9);play=button("▶  Speak",WHITE,INK,v->app.toggle());add(player,play,0,-2,1);
        space(player,8);stop=button("■  Stop",INK,0xfff3f0f5,v->app.stop());add(player,stop,0,-2,.84f);
        space(player,8);rate=button("",INK,0,v->chooseRate());add(player,rate,0,-2,.7f);reader.addView(player);
        voice=button("",GREEN,0,v->chooseVoice());voice.setGravity(Gravity.CENTER_VERTICAL);pad(voice,17,5);divider(reader);reader.addView(voice,new LinearLayout.LayoutParams(-1,-2));
        page.addView(reader);space(page,11);
        if(Build.VERSION.SDK_INT>=30){
            quickButton=button("Set up Quick capture",GREEN,0x140e7659,v->quickSetup());
            page.addView(quickButton);
        }
        TextView pin=button("Notification shortcut",GREEN,0,v->shortcut());
        page.addView(pin);
        page.setFocusableInTouchMode(true);page.requestFocus();
        setContentView(scroll);
        if(state==null)handle(getIntent());
        render();
    }
    @Override public void onStart(){super.onStart();app.update=refresh;render();}
    @Override public void onStop(){if(app.update==refresh)app.update=null;super.onStop();}
    @Override protected void onNewIntent(Intent i){super.onNewIntent(i);setIntent(i);handle(i);}
    void render(){
        if(rendering)return;rendering=true;
        if(!app.text.contentEquals(editor.getText()))editor.setText(app.text);
        String s=app.text.trim();boolean empty=s.isEmpty();
        int n=empty?0:s.split("\\s+").length;
        String wc=n+(n==1?" word":" words");if(!wc.contentEquals(count.getText()))count.setText(wc);
        play.setEnabled(!empty);play.setAlpha(empty?.50f:1f);play.setText(("Pause".equals(app.phase)?"Ⅱ  ":"▶  ")+app.phase);
        stop.setEnabled(!"Speak".equals(app.phase));stop.setAlpha(stop.isEnabled()?1:.42f);
        rate.setText(String.format(Locale.ROOT,"%.1f×  ▾",app.speed()));
        voice.setText("Voice    "+app.device.labels()[app.voice()]+"   ▾");
        note.setText(app.status);progress.setProgress(app.progress);rendering=false;
    }
    void capture(){
        startActivity(CaptureActivity.request(this));finish();overridePendingTransition(0,0);
    }
    void openImage(){
        try{startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*"),13);}
        catch(ActivityNotFoundException e){app.message("Share an image from Photos instead.");}
    }
    void image(Uri uri){
        if(uri==null||!"content".equals(uri.getScheme())){app.message("Choose a local image.");return;}
        startActivity(CaptureActivity.request(this).setData(uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION));
    }
    @Override protected void onActivityResult(int request,int result,Intent data){
        super.onActivityResult(request,result,data);
        if(request==13&&result==RESULT_OK&&data!=null)image(data.getData());
    }
    void handle(Intent i){
        if(Intent.ACTION_SEND.equals(i.getAction())){
            if(i.getType()!=null&&i.getType().startsWith("image/"))image(i.getParcelableExtra(Intent.EXTRA_STREAM));
            else accept(i.getCharSequenceExtra(Intent.EXTRA_TEXT));
        }else if(Intent.ACTION_PROCESS_TEXT.equals(i.getAction()))accept(i.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT));
    }
    void accept(CharSequence s){if(s!=null&&s.toString().trim().length()>0)app.set(s.toString(),false);else app.message("No text found.");}
    void paste(){
        ClipData clip=getSystemService(android.content.ClipboardManager.class).getPrimaryClip();
        if(clip==null||clip.getItemCount()==0){app.message("Copy text or an image first.");return;}
        ClipData.Item item=clip.getItemAt(0);
        if(item.getText()!=null)accept(item.getText());else image(item.getUri());
    }
    void chooseVoice(){
        AlertDialog dialog=new AlertDialog.Builder(this).setTitle("Reading voice")
            .setSingleChoiceItems(app.device.labels(),app.voice(),(d,i)->{
                app.stop();
                app.prefs.edit().putInt("voice",i<3?i:0).putString("deviceVoice",i>=3?app.device.name(i):null).apply();
                render();app.warm();
            }).setNeutralButton("Preview",null).setNegativeButton("Stop",null).setPositiveButton("Done",null).show();
        dialog.getButton(AlertDialog.BUTTON_NEUTRAL).setOnClickListener(v->app.preview());
        dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setOnClickListener(v->app.stop());
    }
    void chooseRate(){
        String[] opts=new String[RATES.length];int at=0;
        for(int i=0;i<RATES.length;i++){opts[i]=String.format(Locale.ROOT,"%.1f×",RATES[i]);if(app.speed()==RATES[i])at=i;}
        new AlertDialog.Builder(this).setTitle("Reading speed").setSingleChoiceItems(opts,at,(d,i)->{
            app.prefs.edit().putFloat("rate",RATES[i]).apply();render();d.dismiss();
            if(!"Speak".equals(app.phase))app.message("Speed applies to new phrases");
        }).show();
    }
    @Override public void onResume(){
        super.onResume();
        if(quickButton!=null)quickButton.setText(QuickCapture.ready()?"Quick capture  ·  On":"Set up Quick capture");
    }
    void quickSetup(){
        new AlertDialog.Builder(this).setTitle("Quick capture")
            .setMessage("Android Accessibility can let ReadSnap capture the screen without a casting prompt. ReadSnap takes one screenshot only when you use Select area or a shortcut. It reads your selection on this phone. Auto-copy replaces the clipboard.\n\nIn Accessibility, open Downloaded apps or Installed services and turn on ReadSnap. Turn it off there any time to use Android’s screen-sharing prompt instead.")
            .setNegativeButton("Cancel",null)
            .setPositiveButton("Open Accessibility",(dialog,id)->{
                try{startActivity(new Intent(android.provider.Settings.ACTION_ACCESSIBILITY_SETTINGS));}
                catch(ActivityNotFoundException e){Toast.makeText(this,"Open Android Settings → Accessibility → ReadSnap.",Toast.LENGTH_LONG).show();}
            }).show();
    }
    void settings(){
        LinearLayout menu=col();pad(menu,22,6);
        if(Build.VERSION.SDK_INT>=30)menu.addView(button(QuickCapture.ready()?"Quick capture  ·  On":"Set up Quick capture",GREEN,0,v->quickSetup()));
        menu.addView(toggle("Keep line breaks","lines"));menu.addView(toggle("Show reader after capture","reader"));
        TextView mode=button("Text recognition · "+ReadSnap.MODES[app.prefs.getInt("ocr",0)],GREEN,0,null);
        mode.setOnClickListener(v->new AlertDialog.Builder(this).setTitle("Text recognition").setSingleChoiceItems(ReadSnap.MODES,app.prefs.getInt("ocr",0),(d,i)->{
            app.prefs.edit().putInt("ocr",i).apply();mode.setText("Text recognition · "+ReadSnap.MODES[i]);d.dismiss();
        }).show());
        menu.addView(mode);menu.addView(button("Personal pronunciations",GREEN,0,v->custom()));
        menu.addView(button("Quick Settings shortcut",GREEN,0,v->tile()));
        menu.addView(button("Notification shortcut",GREEN,0,v->shortcut()));
        if(Build.VERSION.SDK_INT>=33&&checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED)
            menu.addView(button("Enable playback notifications",GREEN,0,v->requestPermissions(new String[]{android.Manifest.permission.POST_NOTIFICATIONS},22)));
        menu.addView(label("Processing stays on this phone. Auto-copy replaces your clipboard. Standard capture needs confirmation for each session.",13,MUTED,false));
        ScrollView wrap=new ScrollView(this);wrap.addView(menu);
        new AlertDialog.Builder(this).setTitle("ReadSnap settings").setView(wrap).setPositiveButton("Done",null).show();
    }
    void custom(){
        EditText field=new EditText(this);field.setText(app.prefs.getString("custom",""));field.setHint("Pune = पुणे");field.setMinLines(3);field.setMaxLines(7);field.setGravity(Gravity.TOP);pad(field,22,10);
        new AlertDialog.Builder(this).setTitle("Pronunciations").setMessage("Add one English spelling and its Hindi sound per line. Indian voices will use these words.").setView(field)
            .setPositiveButton("Save",(d,i)->app.prefs.edit().putString("custom",field.getText().toString()).apply()).setNegativeButton("Cancel",null).show();
    }
    void shortcut(){
        boolean pinned=app.option("pin");
        new AlertDialog.Builder(this).setTitle("Circle to read")
            .setMessage("Show a shortcut in your notifications. From any page, tap Circle to read, confirm if asked, then circle the words and tap ✓ Read. You’ll stay in the same app.")
            .setPositiveButton(pinned?"Remove shortcut":"Add shortcut",(d,which)->{
                if(pinned){app.pinShortcut(false);return;}
                if(Build.VERSION.SDK_INT>=33&&checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED)
                    requestPermissions(new String[]{android.Manifest.permission.POST_NOTIFICATIONS},23);
                else app.pinShortcut(true);
            }).setNegativeButton("Cancel",null).show();
    }
    @Override public void onRequestPermissionsResult(int code,String[] names,int[] results){
        super.onRequestPermissionsResult(code,names,results);
        if(code==23&&results.length>0&&results[0]==PackageManager.PERMISSION_GRANTED)app.pinShortcut(true);
    }
    void tile(){
        if(Build.VERSION.SDK_INT>=33){
            try{getSystemService(StatusBarManager.class).requestAddTileService(new ComponentName(this,ReadTile.class),"ReadSnap",Icon.createWithResource(this,R.drawable.ic_read),getMainExecutor(),r->{
                if(r==StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED||r==StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED)
                    Toast.makeText(this,"ReadSnap added. Tap its tile, circle text, then tap ✓ Read.",Toast.LENGTH_LONG).show();
                else tileHelp();
            });return;}catch(Exception ignored){}
        }
        tileHelp();
    }
    void tileHelp(){new AlertDialog.Builder(this).setTitle("Read from any app").setMessage("Swipe down from the top right. In Control Center or Quick Settings, tap Edit and move ReadSnap into the active tiles.\n\nOn the page you want to hear, tap the tile, confirm if asked, circle or drag over the text and tap ✓ Read.").setPositiveButton("Got it",null).setNeutralButton("Notification shortcut",(d,i)->shortcut()).show();}
    static class Wave extends View {
        final Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);
        final int[] bars={5,12,22,9,33,47,26,68,37,19,41,13,22,9,5};
        Wave(Context c){super(c);}
        @Override protected void onDraw(Canvas c){
            float k=Math.min(getWidth()/148f,getHeight()/122f);c.translate(getWidth()/2f,getHeight()/2f);c.scale(k,k);
            p.setShader(null);p.setStyle(Paint.Style.FILL);p.setColor(0x30ffffff);
            for(int x=-72;x<=72;x+=8)for(int y=-56;y<=56;y+=8)c.drawCircle(x,y,.7f,p);
            p.setStyle(Paint.Style.STROKE);p.setStrokeCap(Paint.Cap.ROUND);p.setStrokeWidth(2.2f);p.setColor(0xfff9efe9);
            for(int a:new int[]{-1,1})for(int b:new int[]{-1,1}){
                Path t=new Path();t.moveTo(a*44,b*42);t.lineTo(a*58,b*42);t.quadTo(a*64,b*42,a*64,b*36);t.lineTo(a*64,b*24);c.drawPath(t,p);
            }
            p.setStyle(Paint.Style.FILL);p.setShader(new LinearGradient(0,-32,0,32,0xffffd484,0xffff775f,Shader.TileMode.CLAMP));
            for(int i=0;i<bars.length;i++){float x=(i-7)*7;c.drawRoundRect(x-2.15f,-bars[i]*.5f,x+2.15f,bars[i]*.5f,2.1f,2.1f,p);}
        }
    }
}
