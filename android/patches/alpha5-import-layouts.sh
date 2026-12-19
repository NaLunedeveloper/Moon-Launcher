#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java"
mkdir -p "$JAVA/net/kdt/pojavlaunch/customcontrols"
cat > "$JAVA/net/kdt/pojavlaunch/customcontrols/MoonLayoutImporter.java" <<'JAVA'
package net.kdt.pojavlaunch.customcontrols;

import android.content.Context;
import com.movtery.zalithlauncher.ui.subassembly.customcontrols.ControlInfoData;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Map;

/** Imports compatible touch-button layouts from supported external JSON formats. Unsupported controls are skipped. */
public final class MoonLayoutImporter {
    private static final Map<Integer,Integer> FCL_KEYS = new HashMap<>();
    static {
        int[] from={2,3,4,5,6,7,8,9,10,11,16,17,18,19,20,21,22,23,24,25,30,31,32,33,34,35,36,37,38,44,45,46,47,48,49,50,57,1,14,15,28,29,42,54,56,58,59,60,61,62,63,64,65,66,67,68,87,88,103,105,106,108};
        int[] to={49,50,51,52,53,54,55,56,57,48,81,87,69,82,84,89,85,73,79,80,65,83,68,70,71,72,74,75,76,90,88,67,86,66,78,77,32,256,259,258,257,341,340,344,342,280,290,291,292,293,294,295,296,297,298,299,320,321,265,263,262,264};
        for(int i=0;i<from.length;i++) FCL_KEYS.put(from[i],to[i]);
        FCL_KEYS.put(1000,ControlData.SPECIALBTN_MOUSEPRI);
        FCL_KEYS.put(1001,ControlData.SPECIALBTN_MOUSEMID);
        FCL_KEYS.put(1002,ControlData.SPECIALBTN_MOUSESEC);
        FCL_KEYS.put(1003,ControlData.SPECIALBTN_SCROLLUP);
        FCL_KEYS.put(1004,ControlData.SPECIALBTN_SCROLLDOWN);
    }
    private MoonLayoutImporter(){}
    public static boolean isZl2(JSONObject o){return o!=null && o.opt("layers") instanceof JSONArray;}
    public static boolean isFcl(JSONObject o){return o!=null && o.opt("viewGroups") instanceof JSONArray;}

    public static CustomControls fromZl2(Context ctx, JSONObject root) throws Exception {
        CustomControls out=new CustomControls(); JSONArray layers=root.optJSONArray("layers"); int count=0;
        for(int i=0;i<layers.length();i++){
            JSONObject layer=layers.optJSONObject(i); if(layer==null) continue;
            JSONArray buttons=layer.optJSONArray("normalButtons"); if(buttons==null) continue;
            for(int j=0;j<buttons.length();j++){
                JSONObject b=buttons.optJSONObject(j); if(b==null) continue;
                JSONObject pos=b.optJSONObject("position"), size=b.optJSONObject("buttonSize");
                if(pos==null||size==null) continue;
                int[] keys=zl2Keys(b.optJSONArray("clickEvents")); if(keys.length==0) continue;
                JSONObject labelObj=b.optJSONObject("text");
                String label=labelObj==null?"Button":labelObj.optString("default","Button");
                float x=(float)(pos.optDouble("x",0)/10000d), y=(float)(pos.optDouble("y",0)/10000d);
                float w=clamp((float)size.optDouble("widthDp",50),24,240);
                float h=clamp((float)size.optDouble("heightDp",50),24,240);
                String vis=b.optString("visibilityType",layer.optString("visibilityType","always"));
                out.mControlDataList.add(make(label,keys,x,y,w,h,vis,0x4d000000,0xffffffff,0,0)); count++;
            }
        }
        if(count==0) throw new IllegalArgumentException("No compatible buttons were found in this layout.");
        fillInfo(out,root.optJSONObject("info"),"Imported Moon layout");
        out.mControlInfoDataList.desc=append(out.mControlInfoDataList.desc,"Imported into Moon Launcher. Joysticks, text boxes, drawers and non-key actions may be skipped.");
        return out;
    }

    public static CustomControls fromFcl(Context ctx, JSONObject root) throws Exception {
        CustomControls out=new CustomControls(); JSONArray groups=root.optJSONArray("viewGroups"); int count=0;
        for(int i=0;i<groups.length();i++){
            JSONObject group=groups.optJSONObject(i); if(group==null) continue;
            JSONObject data=group.optJSONObject("viewData"); if(data==null) continue;
            JSONArray buttons=data.optJSONArray("buttonList"); if(buttons==null) continue;
            for(int j=0;j<buttons.length();j++){
                JSONObject b=buttons.optJSONObject(j), base=b==null?null:b.optJSONObject("baseInfo");
                if(b==null||base==null) continue;
                int[] keys=fclKeys(b.optJSONObject("event")); if(keys.length==0) continue;
                float x=(float)(base.optDouble("xPosition",0)/1000d), y=(float)(base.optDouble("yPosition",0)/1000d);
                float w=dimension(base,"percentageWidth","absoluteWidth"), h=dimension(base,"percentageHeight","absoluteHeight");
                String vis=base.optString("visibilityType",group.optString("visibility","VISIBLE"));
                JSONObject style=findStyle(root.optJSONArray("buttonStyles"),b.optString("style","Default"));
                int bg=style==null?0x4d000000:style.optInt("fillColor",0x4d000000);
                int stroke=style==null?0xffffffff:style.optInt("strokeColor",0xffffffff);
                float sw=style==null?0:(float)style.optDouble("strokeWidth",0);
                float radius=style==null?0:(float)style.optDouble("cornerRadius",0);
                out.mControlDataList.add(make(b.optString("text","Button"),keys,x,y,w,h,vis,bg,stroke,sw,radius)); count++;
            }
        }
        if(count==0) throw new IllegalArgumentException("No compatible FCL buttons were found.");
        ControlInfoData info=new ControlInfoData();
        info.name=root.optString("name","Imported FCL layout"); info.author=root.optString("author","");
        info.version=root.optString("version",""); info.desc=append(root.optString("description",""),
            "Converted from FCL. Direction pads, drawers, gestures and multi-action events may be skipped.");
        out.mControlInfoDataList=info; out.scaledAt=100f; return out;
    }

    private static int[] fclKeys(JSONObject event){
        if(event==null)return new int[0]; JSONObject press=event.optJSONObject("pressEvent"),click=event.optJSONObject("clickEvent");
        JSONArray a=press==null?null:press.optJSONArray("outputKeycodes");
        if(a==null||a.length()==0) a=click==null?null:click.optJSONArray("outputKeycodes");
        ArrayList<Integer> list=new ArrayList<>(); if(a!=null) for(int i=0;i<a.length()&&list.size()<4;i++){
            Integer key=FCL_KEYS.get(a.optInt(i,Integer.MIN_VALUE)); if(key!=null)list.add(key);
        } return ints(list);
    }
    private static int[] zl2Keys(JSONArray a){
        ArrayList<Integer> list=new ArrayList<>(); if(a!=null)for(int i=0;i<a.length()&&list.size()<4;i++){
            JSONObject e=a.optJSONObject(i); if(e==null)continue; String type=e.optString("type","");
            Integer k=glfw(e.optString("key","")); if(k!=null&&(type.equals("key")||type.equals("launcher_event")))list.add(k);
        } return ints(list);
    }
    private static Integer glfw(String key){
        if(key.startsWith("GLFW_KEY_")){
            String n=key.substring(9); if(n.length()==1){char c=n.charAt(0);if(c>='A'&&c<='Z'||c>='0'&&c<='9')return (int)c;}
            if(n.matches("F([1-9]|1[0-9]|2[0-4])"))return 289+Integer.parseInt(n.substring(1));
            String[] names={"SPACE","ESCAPE","ENTER","TAB","BACKSPACE","LEFT_SHIFT","RIGHT_SHIFT","LEFT_CONTROL","RIGHT_CONTROL","LEFT_ALT","RIGHT_ALT","UP","DOWN","LEFT","RIGHT"};
            int[] values={32,256,257,258,259,340,344,341,345,342,346,265,264,263,262};
            for(int i=0;i<names.length;i++)if(names[i].equals(n))return values[i];
        }
        if(key.equals("GLFW_MOUSE_BUTTON_LEFT"))return ControlData.SPECIALBTN_MOUSEPRI;
        if(key.equals("GLFW_MOUSE_BUTTON_RIGHT"))return ControlData.SPECIALBTN_MOUSESEC;
        if(key.equals("GLFW_MOUSE_BUTTON_MIDDLE"))return ControlData.SPECIALBTN_MOUSEMID;
        return null;
    }
    private static float dimension(JSONObject b,String percent,String absolute){
        JSONObject p=b.optJSONObject(percent); return clamp((float)(p==null?b.optDouble(absolute,50):p.optDouble("size",b.optDouble(absolute,50))),24,240);
    }
    private static JSONObject findStyle(JSONArray a,String name){
        if(a==null)return null; for(int i=0;i<a.length();i++){JSONObject o=a.optJSONObject(i);if(o!=null&&name.equals(o.optString("name")))return o;}
        return a.optJSONObject(0);
    }
    private static ControlData make(String name,int[] keys,float x,float y,float w,float h,String visibility,int bg,int stroke,float sw,float radius){
        String dx="("+clamp(x,0,1)+") * ${screen_width}";
        String dy="("+clamp(y,0,1)+") * ${screen_height}";
        String v=visibility==null?"":visibility.toUpperCase();
        boolean game=v.equals("ALWAYS")||v.equals("VISIBLE")||v.equals("IN_GAME")||v.equals("GAME");
        boolean menu=v.equals("ALWAYS")||v.equals("VISIBLE")||v.equals("IN_MENU")||v.equals("MENU");
        if(!game&&!menu){game=true;menu=true;}
        return new ControlData(name,keys,dx,dy,w,h,false,1f,bg,stroke,sw,radius,game,menu,false,false);
    }
    private static String localized(JSONObject source,String key,String fallback){
        if(source==null)return fallback;
        JSONObject value=source.optJSONObject(key);
        return value==null?source.optString(key,fallback):value.optString("default",fallback);
    }
    private static void fillInfo(CustomControls out,JSONObject source,String fallback){
        ControlInfoData i=new ControlInfoData();
        i.name=localized(source,"name",fallback);
        i.author=localized(source,"author","");
        i.version=source==null?"":source.optString("versionName",source.optString("version",""));
        i.desc=localized(source,"description","");
        out.mControlInfoDataList=i; out.scaledAt=100f;
    }
    private static String append(String a,String b){return a==null||a.trim().isEmpty()?b:a+" "+b;}
    private static int[] ints(ArrayList<Integer> a){int[] r=new int[a.size()];for(int i=0;i<a.size();i++)r[i]=a.get(i);return r;}
    private static float clamp(float x,float min,float max){return Math.max(min,Math.min(max,x));}
}
JAVA

python3 - "$JAVA/net/kdt/pojavlaunch/customcontrols/LayoutConverter.java" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1]); s=p.read_text(encoding="utf-8")
old='''        if (!layoutJobj.has("version")) { //v1 layout
            CustomControls layout = LayoutConverter.convertV1Layout(layoutJobj);
            if (jsonPath != null) layout.save(jsonPath);
            return layout;
        } else {'''
new='''        if (MoonLayoutImporter.isZl2(layoutJobj)) {
            CustomControls layout = MoonLayoutImporter.fromZl2(ctx, layoutJobj);
            if (jsonPath != null) layout.save(jsonPath);
            return layout;
        }
        if (MoonLayoutImporter.isFcl(layoutJobj)) {
            CustomControls layout = MoonLayoutImporter.fromFcl(ctx, layoutJobj);
            if (jsonPath != null) layout.save(jsonPath);
            return layout;
        }
        if (!layoutJobj.has("version")) { //v1 legacy layout
            if (!layoutJobj.has("mControlDataList")) {
                throw new IOException("Unknown layout format. Supported imports: Moon and compatible external button layouts.");
            }
            CustomControls layout = LayoutConverter.convertV1Layout(layoutJobj);
            if (jsonPath != null) layout.save(jsonPath);
            return layout;
        } else {'''
if old not in s: raise SystemExit("Cannot locate LayoutConverter version detection block")
p.write_text(s.replace(old,new,1),encoding="utf-8")
print("Installed Moon-compatible external control layout importer.")
PY
echo "Moon layout importer installed."
