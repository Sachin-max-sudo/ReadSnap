using System.Text.RegularExpressions;
namespace ReadSnap;

// Convert only what the synthesizer receives. Clipboard text keeps the original spelling.
sealed class Pronunciation {
    readonly Dictionary<string,string> hi,en,local,roman,pairs;
    readonly HashSet<string> markers,english;
    static readonly Regex Latin=new(@"\b[A-Za-z]+\b"), Number=new(@"^([0-9]{1,3})[.)]\s+"),
        HindiScript=new(@"[\u0900-\u097f]"), SpokenWord=new(@"[\p{L}\p{N}]");
    static readonly HashSet<string> Initials=new("IT HR UI UX GST UPI OTP API CSV HTML CSS URL PIN CEO BJP IPL IAS IIT MBA MBBS USB EMI ATM SMS".Split(' '));
    static readonly string[] Letters="ए बी सी डी ई एफ़ जी एच आई जे के एल एम एन ओ पी क्यू आर एस टी यू वी डब्ल्यू एक्स वाई ज़ेड".Split(' ');
    internal Pronunciation(string dir){
        Dictionary<string,string> Load(string name,char sep='\t'){
            var d=new Dictionary<string,string>(StringComparer.Ordinal);
            foreach(var line in File.ReadLines(Path.Combine(dir,name))){
                int i=line.IndexOf(sep);
                if(i>0 && line[0]!='#') d[line[..i]]=line[(i+1)..];
            }
            return d;
        }
        HashSet<string> ReadSet(string name)=>new(File.ReadAllText(Path.Combine(dir,name)).Trim().Split(' '));
        hi=Load("Dakshina.tsv"); en=Load("English.tsv");
        pairs=Load("pairs.tsv");
        local=Load("India.txt",' ');roman=Load("roman.tsv");
        markers=ReadSet("markers.txt"); english=ReadSet("englishMarkers.txt");
    }
    bool Hindi(string text){
        if(HindiScript.IsMatch(text))return true;
        int total=0,hits=0;bool distinct=false;
        foreach(Match m in Latin.Matches(text.ToLowerInvariant())){
            total++;string k=m.Value;
            if(markers.Contains(k)||(k.Length>3&&roman.ContainsKey(k)&&!en.ContainsKey(k)&&!local.ContainsKey(k))||(k.Length>2&&hi.ContainsKey(k)&&!en.ContainsKey(k)&&!local.ContainsKey(k))){
                if(++hits>=2)return true;
                distinct=k is not ("mere" or "hum" or "kar");
            }
        }
        return total<=6&&distinct;
    }
    public List<string> Split(string text,bool indian,string corrections){
        Dictionary<string,string> own=new();
        foreach(string rule in corrections.Split('\n')){
            int i=rule.IndexOf('=');
            if(i>0&&rule[(i+1)..].Trim().Length>0)own[rule[..i].Trim().ToLowerInvariant()]=rule[(i+1)..].Trim();
        }
        string ConvertLine(string line,bool context){
            line=Regex.Replace(line.Replace(" / ",", "),@"(?i)\b(bol|padh|dekh|kar|sun|samajh|samjh|chal|mil|aa|ja) (nahi|nhi|nahin) pata\b","$1 $2 paata");
            line=Regex.Replace(line,@"\b([Ww]ith|[Gg]enerative|[Oo]pen|[Uu]sing) Al\b","$1 AI");
            bool hindi=Hindi(line)||(context&&Latin.Matches(line).Count(m=>english.Contains(m.Value.ToLowerInvariant()))<2);
            var keys=Latin.Matches(line).Select(m=>m.Value.ToLowerInvariant()).Prepend("").Append("").ToArray();
            int pos=0;
            return Latin.Replace(line,m=>{
                pos++;
                string t=m.Value,k=t.ToLowerInvariant();
                string Spell()=>string.Join(" ",t.Select(c=>Letters[c-'A']));
                if(own.TryGetValue(k,out var value))return value;
                if(Initials.Contains(t)||t=="I")return Spell();
                if(hindi){
                    if(pairs.TryGetValue(k+">"+keys[pos+1],out value)||pairs.TryGetValue(keys[pos-1]+"<"+k,out value))return value;
                    if(roman.TryGetValue(k,out value))return value;
                }
                if(local.TryGetValue(k,out value))return value;
                if(hindi&&t.Length>2&&hi.TryGetValue(k,out value))return value;
                if(en.TryGetValue(k,out value)||hi.TryGetValue(k,out value))return value;
                return t.Length<=5&&t==t.ToUpperInvariant()?Spell():t;
            }).Replace("(",", ").Replace(')',' ').Replace("&",hindi?" और ":" ऐंड ").Replace('*',' ').Replace('•',' ').Replace('_',' ');
        }
        List<string> output=new();
        string buffer="";
        void Flush(){
            var s=buffer.Trim();buffer="";
            if(!SpokenWord.IsMatch(s))return;
            if(indian){
                if(s.EndsWith('।'))s=s[..^1];
                if(s.EndsWith("स्टेज")||s.EndsWith("लिंक")||s.EndsWith("सिग्नेचर"))s+=",";
                else if(!".?!:;,".Contains(s[^1]))s+=".";
            }
            output.Add(s);
        }
        bool context=indian&&Hindi(text),numbered=false;
        foreach(string row in text.Split('\n')){
            string line=row.Trim();
            if(line==""){Flush();numbered=false;continue;}
            bool item=Number.IsMatch(line);
            bool head=line.Length<45&&line==line.ToUpperInvariant()&&Latin.IsMatch(line)&&!line.Any(char.IsDigit);
            if(item||head||line.StartsWith('•')||(numbered&&char.IsUpper(line[0])&&!buffer.EndsWith(',')))Flush();
            if(head)numbered=false;
            if(item)numbered=true;
            var sentence=indian?ConvertLine(line,context):line;
            if(item&&indian)sentence=Number.Replace(sentence,"$1, ");
            foreach(var part in sentence.Split((char[]?)null,StringSplitOptions.RemoveEmptyEntries)){
                int cap=output.Count==0?120:230;
                if(buffer.Length+part.Length>cap)Flush();
                string word=part;
                while(word.Length>210){
                    int n=char.IsHighSurrogate(word[209])?209:210;
                    buffer=word[..n];Flush();word=word[n..];
                }
                buffer+=(buffer.Length>0?" ":"")+word;
                var end=word[^1];
                if("!?।".Contains(end)||(end=='.'&&!char.IsDigit(word[0]))||(",;:".Contains(end)&&buffer.Length>cap/2))Flush();
            }
            if(head||line.EndsWith(':'))Flush();
        }
        Flush();return output;
    }
}
