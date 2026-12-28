package in.bolsnap.reader;

import android.graphics.Bitmap;
import com.google.mlkit.vision.common.InputImage;
import com.google.mlkit.vision.text.*;
import com.google.mlkit.vision.text.latin.TextRecognizerOptions;
import com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions;
import java.util.*;
import java.util.regex.Pattern;
import java.util.function.Consumer;

final class Recognize {
    static final Pattern HINDI=Pattern.compile("[\\u0900-\\u097f]");
    static boolean hasHindi(String value){
        int letters=0;
        for(int i=0;i<value.length();i++){
            char c=value.charAt(i);
            if(c>=0x0900&&c<=0x097f&&Character.isLetter(c))letters++;
        }
        return letters>=2||(letters==1&&value.length()<5);
    }
    static void read(Bitmap bitmap,int mode,Consumer<String> result){
        // Give small chat text more pixels. Only a temporary copy of the selected region is processed.
        int w=bitmap.getWidth(),h=bitmap.getHeight();
        if(w<950&&Math.max(w,h)<=1500){
            try{
                Bitmap larger=Bitmap.createScaledBitmap(bitmap,2*w,2*h,true);
                process(larger,mode,text->{larger.recycle();result.accept(text);});return;
            }catch(OutOfMemoryError ignored){}
        }
        process(bitmap,mode,result);
    }
    private static void process(Bitmap bitmap,int mode,Consumer<String> result){
        try{
            InputImage image=InputImage.fromBitmap(bitmap,0);
            if(mode==2)pass(image,false,result);
            else pass(image,true,first->{
                if(mode==1||hasHindi(first))result.accept(first);
                else pass(image,false,second->result.accept(second.isEmpty()?first:second));
            });
        }catch(RuntimeException e){result.accept("");}
    }
    private static void pass(InputImage image,boolean devanagari,Consumer<String> done){
        try {
            TextRecognizer reader=devanagari?TextRecognition.getClient(new DevanagariTextRecognizerOptions.Builder().build()):TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS);
            reader.process(image).addOnCompleteListener(task->{
                String value="";
                if(task.isSuccessful()){
                    ArrayList<Text.Line> lines=new ArrayList<>();
                    for(Text.TextBlock b:task.getResult().getTextBlocks())lines.addAll(b.getLines());
                    lines.sort(Comparator.comparingInt(l->l.getBoundingBox()==null?0:l.getBoundingBox().top));
                    StringBuilder out=new StringBuilder();
                    for(Text.Line l:lines)out.append(l.getText()).append('\n');
                    value=out.toString().trim();
                }
                reader.close();done.accept(value);
            });
        }catch(RuntimeException e){done.accept("");}
    }
}
