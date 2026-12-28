package in.bolsnap.reader;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.regex.*;

/** Speech-only transformations. The editor and clipboard retain the user's spelling. */
final class Pronunciation {
    interface Files { InputStream open(String name) throws IOException; }
    private final Map<String,String> hi, en, local, words,pairs;
    private final Set<String> markers, english;
    private static final Pattern LATIN=Pattern.compile("\\b[A-Za-z]+\\b"), NUMBER=Pattern.compile("^([0-9]{1,3})[.)]\\s+"),
        DEV=Pattern.compile("[\\u0900-\\u097f]"), SPOKEN=Pattern.compile("[\\p{L}\\p{N}]"),
        AI=Pattern.compile("\\b([Ww]ith|[Gg]enerative|[Oo]pen|[Uu]sing) Al\\b");
    private static final String[] LETTERS="ए बी सी डी ई एफ़ जी एच आई जे के एल एम एन ओ पी क्यू आर एस टी यू वी डब्ल्यू एक्स वाई ज़ेड".split(" ");
    private static final Set<String> CAPS=new HashSet<>(Arrays.asList("IT HR UI UX GST UPI OTP API CSV HTML CSS URL PIN CEO BJP IPL IAS IIT MBA MBBS USB EMI ATM SMS".split(" ")));
    Pronunciation(Files files) throws IOException {
        pairs=read(files,"pairs.tsv",'\t');
        words=read(files,"roman.tsv",'\t');
        local=read(files,"India.txt",' ');
        markers=set(files,"markers.txt");
        english=set(files,"englishMarkers.txt");
        hi=read(files,"Dakshina.tsv",'\t');
        en=read(files,"English.tsv",'\t');
    }
    static BufferedReader reader(Files f,String name)throws IOException {
        return new BufferedReader(new InputStreamReader(f.open(name),StandardCharsets.UTF_8),32768);
    }
    static Map<String,String> read(Files f,String name,char sep)throws IOException {
        Map<String,String> result=new HashMap<>();
        try(BufferedReader r=reader(f,name)){
            for(String s;(s=r.readLine())!=null;){
                int pos=s.indexOf(sep);
                if(pos>0&&!s.startsWith("#")) result.put(s.substring(0,pos),s.substring(pos+1));
            }
        }
        return result;
    }
    static Set<String> set(Files f,String name)throws IOException{
        try(BufferedReader r=reader(f,name)){return new HashSet<>(Arrays.asList(r.readLine().trim().split(" ")));}
    }
    boolean hindi(String text){
        if(DEV.matcher(text).find())return true;
        Matcher m=LATIN.matcher(text.toLowerCase(Locale.ROOT));
        int total=0,hits=0;boolean distinct=false;
        while(m.find()){
            total++;
            String k=m.group();
            if(markers.contains(k)||(k.length()>3&&words.containsKey(k)&&!en.containsKey(k)&&!local.containsKey(k))||(k.length()>2&&hi.containsKey(k)&&!en.containsKey(k)&&!local.containsKey(k))){
                if(++hits>=2)return true;
                distinct=!k.equals("mere")&&!k.equals("hum")&&!k.equals("kar");
            }
        }
        return total<=6&&distinct;
    }
    static String spell(String token){
        StringBuilder out=new StringBuilder();
        for(char c:token.toCharArray()){if(out.length()!=0)out.append(' ');out.append(LETTERS[c-'A']);}
        return out.toString();
    }
    private String token(String token,boolean roman,Map<String,String> own,String prev,String next){
        String key=token.toLowerCase(Locale.ROOT),v=own.get(key);
        if(v!=null)return v;
        if(CAPS.contains(token)||token.equals("I"))return spell(token);
        if(roman){
            v=pairs.get(key+">"+next);
            if(v==null)v=pairs.get(prev+"<"+key);
            if(v!=null)return v;
            if((v=words.get(key))!=null)return v;
        }
        if((v=local.get(key))!=null)return v;
        if(roman&&key.length()>2&&(v=hi.get(key))!=null)return v;
        if((v=en.get(key))!=null||(v=hi.get(key))!=null)return v;
        if(token.length()<=5&&token.equals(token.toUpperCase(Locale.ROOT)))return spell(token);
        return token;
    }
    String spoken(String line,boolean context,Map<String,String> own){
        line=line.replace(" / ",", ").replaceAll("(?i)\\b(bol|padh|dekh|kar|sun|samajh|samjh|chal|mil|aa|ja) (nahi|nhi|nahin) pata\\b","$1 $2 paata");
        line=AI.matcher(line).replaceAll("$1 AI");
        Matcher m=LATIN.matcher(line);int englishCount=0;
        List<String> keys=new ArrayList<>();keys.add("");
        while(m.find()){
            String k=m.group().toLowerCase(Locale.ROOT);keys.add(k);
            if(english.contains(k))englishCount++;
        }
        keys.add("");int pos=0;
        boolean roman=hindi(line)||(context&&englishCount<2);
        StringBuilder out=new StringBuilder();int last=0;
        m.reset();
        while(m.find()){
            out.append(line,last,m.start()).append(token(m.group(),roman,own,keys.get(pos),keys.get(pos+2)));pos++;
            last=m.end();
        }
        return out.append(line,last,line.length()).toString().replace("(",", ").replace(')',' ').replace("&",roman?" और ":" ऐंड ").replace('*',' ').replace('•',' ').replace('_',' ');
    }
    static void flush(List<String> result,StringBuilder current,boolean indian){
        String s=current.toString().trim();current.setLength(0);
        if(!SPOKEN.matcher(s).find())return;
        if(indian){
            if(s.endsWith("।"))s=s.substring(0,s.length()-1);
            if(s.endsWith("स्टेज")||s.endsWith("लिंक")||s.endsWith("सिग्नेचर"))s+=",";
            else if(!s.isEmpty()&&".?!:;,".indexOf(s.charAt(s.length()-1))<0)s+=".";
        }
        if(!s.isEmpty())result.add(s);
    }
    List<String> phrases(String text,boolean indian,String exceptions){
        Map<String,String> own=new HashMap<>();
        for(String rule:exceptions.split("\n")){
            int i=rule.indexOf('=');
            if(i>0&&!rule.substring(i+1).trim().isEmpty())own.put(rule.substring(0,i).trim().toLowerCase(Locale.ROOT),rule.substring(i+1).trim());
        }
        boolean context=indian&&hindi(text),numbered=false;
        List<String> result=new ArrayList<>();
        StringBuilder current=new StringBuilder();
        for(String row:text.split("\\r?\\n")){
            String line=row.trim();
            if(line.isEmpty()){flush(result,current,indian);numbered=false;continue;}
            boolean item=NUMBER.matcher(line).find();
            boolean header=line.length()<45&&line.equals(line.toUpperCase(Locale.ROOT))&&LATIN.matcher(line).find()&&!line.matches(".*[0-9].*");
            if(header||item||line.startsWith("•")||(numbered&&Character.isUpperCase(line.charAt(0))&&current.length()>0&&current.charAt(current.length()-1)!=','))flush(result,current,indian);
            if(header)numbered=false;
            if(item)numbered=true;
            String sentence=indian?spoken(line,context,own):line;
            if(indian&&item)sentence=NUMBER.matcher(sentence).replaceFirst("$1, ");
            for(String part:sentence.split("\\s+")){
                if(part.isEmpty())continue;
                int cap=result.isEmpty()?120:230;
                if(current.length()+part.length()>cap)flush(result,current,indian);
                while(part.length()>210){
                    int n=Character.isHighSurrogate(part.charAt(209))?209:210;
                    current.append(part,0,n);flush(result,current,indian);part=part.substring(n);
                }
                if(current.length()>0)current.append(' ');
                current.append(part);
                char end=part.charAt(part.length()-1);
                if("!?।".indexOf(end)>=0||(end=='.'&&!Character.isDigit(part.charAt(0)))||(",;:".indexOf(end)>=0&&current.length()>cap/2))flush(result,current,indian);
            }
            if(header||line.endsWith(":"))flush(result,current,indian);
        }
        flush(result,current,indian);
        return result;
    }
}
