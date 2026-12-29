#if CALIBRATION
using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Text.Json.Nodes;
using ReverieWin.Services;

namespace ReverieWin;

public partial class MainWindow
{
    internal static void CheckLiveSimulator(string folder)
    {
        Directory.CreateDirectory(folder);
        var path=Path.Combine(AppSettings.FolderPath,"settings.json");
        AppSettings.Theme="pink";
        AppSettings.PageMode="both";
        AppSettings.CoverTint="none";
        AppSettings.Translation=true;
        AppSettings.LayoutCover=528;
        AppSettings.Ambient=new AmbientPlan
        {
            Enabled=true, Configured=true, IncludeUsage=true, Auto=true, MusicFirst=true,
            Order=[AmbientPlan.Clock,AmbientPlan.Music,WindowsPages.MeterId,WindowsPages.CooId,"original-quota","original-cost"]
        };
        Check(AppSettings.TrySave(),"seed isolated settings");
        string original=File.ReadAllText(path);
        AppSettings.Theme="night";
        AppSettings.Translation=false;
        AppSettings.LayoutCover=400;
        AppSettings.Ambient=new();
        var session=new SimulatorSession { Live=true };
        var w=new MainWindow(session);
        Calibration.PrepareOffscreen(w);
        w.Show();
        try
        {
            Check(!w._studioFixture && !w._demoSimulator && w._liveSimulator && !session.Tick.IsEnabled,"no sample ticker or studio data");
            Check(w._panelTarget==null && !w._remoteSettings.IsValueCreated && w._engineTarget==null,"no screen ownership or remote control");
            Check(w._hasLiveProfile && w._theme=="pink" && w._showTranslation && AppSettings.LayoutCover==528 && AppSettings.CoverTint=="none","loaded saved look");
            Check(w._boardLayout!.Pages.Count==6 && w._boardPage!.Id==AmbientPlan.Clock,"real schedule");
            Check(w._duration==TimeSpan.Zero && !w._playing && !w._smtc.Connected,"no fake track");
            Check(!AppSettings.UpdateCredential("dummy",null),"no credential changes");
            System.Diagnostics.ProcessStartInfo? requested=null;
            Check(RequestOriginalSettings(()=>true,_=>throw new Exception("unexpected launch")),"wake existing settings without launching");
            Check(RequestOriginalSettings(()=>false,info=>{ requested=info;return new System.Diagnostics.Process(); }) &&
                requested is {Arguments:"--settings",UseShellExecute:false,CreateNoWindow:true} &&
                requested.FileName==Path.Combine(AppContext.BaseDirectory,"ReverieWin.exe") &&
                requested.WorkingDirectory==AppContext.BaseDirectory,"cold start sibling settings without simulator flags");
            Check(!RequestOriginalSettings(()=>false,_=>throw new System.ComponentModel.Win32Exception(2)) &&
                !RequestOriginalSettings(()=>false,_=>null),"report missing settings launcher");
            session.Inspect=true;
            w.UpdateSimulatorChrome();
            Check(session.Details?.Text.Contains("1920")==false,"no fake artwork");
            // The calibration build uses a unique temporary profile. Never generate a
            // heartbeat in the user's profile or in a regular live simulator session.
            var oldPlan=AppSettings.Daily;
            var statusFile=Path.Combine(AppSettings.FolderPath,"pet-presence.json");
            try
            {
                AppSettings.Daily=new DayPlan { PetGlowMode="auto" };
                w.ScenesTick();
                Check(w._thinking==null && w.LiveDetails().Contains(Sk.Tr("未收到状态","No signal")),
                    "no signal means no live demo");
                void Signal(string state,int age)
                {
                    File.WriteAllText(statusFile,System.Text.Json.JsonSerializer.Serialize(
                        new { v=1,updatedAt=DateTime.UtcNow.AddSeconds(-age),state,model="gemini" }));
                    w.ScenesTick();
                }
                Signal("thinking",0);
                Check(w._thinking?.Visibility==Visibility.Visible && w.LiveDetails().Contains(Sk.Tr("思考中","Thinking")),
                    "fresh signal lights actual simulator canvas");
                Signal("idle",0);
                Check(w.LiveDetails().Contains(Sk.Tr("已连接 · 空闲","Connected · idle")),"connected idle is distinct");
                Signal("thinking",20);
                Check(w.LiveDetails().Contains(Sk.Tr("未收到状态","No signal")),"expired signal");
                AppSettings.Daily.PetGlowMode="manual";
                w.ScenesTick();
                Check(w._thinking?.Visibility==Visibility.Visible && w.LiveDetails().Contains(Sk.Tr("手动常亮","Manual")),
                    "manual light independent of heartbeat");
            }
            finally
            {
                File.Delete(statusFile);
                AppSettings.Daily=oldPlan;
                w._thinking?.Update(default,false,false);
            }
            w.SetCompact(true);
            w.UpdateLayout();
            Check(session.Details?.Visibility==Visibility.Collapsed && session.Tabs.Visibility==Visibility.Collapsed &&
                w.SimulatorImage().PixelWidth==1920,"panel-only keeps canvas");
            w.SetCompact(false);
            Check(session.Controls.IsVisible && session.Details?.Visibility==Visibility.Visible,"restore toolbar");
            w.UpdateLayout();
            var ui=new RenderTargetBitmap((int)w.ActualWidth,(int)w.ActualHeight,96,96,PixelFormats.Pbgra32);
            ui.Render((Visual)w.Content);
            using(var file=File.Create(Path.Combine(folder,"live.png")))
            {
                var png=new PngBitmapEncoder();
                png.Frames.Add(BitmapFrame.Create(ui));
                png.Save(file);
            }
            for (int i=0;i<6;i++)
            {
                w.SwitchPage(i);
                Check(w.SimulatorImage() is {PixelWidth:1920,PixelHeight:462},"normal page "+i);
            }
            w.SwitchPage(1);
            Check(w._boardPage!.HasMusic,"saved music tab");
            session.AutoOverride=false;
            w._manualUntil=DateTime.MinValue;
            for(int i=0;i<90;i++)w.AmbientTick();
            Check(w._boardPage.HasMusic && AppSettings.Ambient.Auto,"pause rotation stays local");
            AppSettings.Save();
            Check(File.ReadAllText(path)==original,"no writes during interaction");
            var json=JsonNode.Parse(original)!;
            json["costScanAt"]=DateTime.Now;
            File.WriteAllText(path,json.ToJsonString());
            Check(AppSettings.ReadLive()==LiveSync.Unchanged,"ledger scan ignored");
            var plan=json["ambient"]!;
            plan["order"]=new JsonArray(AmbientPlan.Music,AmbientPlan.Clock);
            plan["includeUsage"]=false;
            json["theme"]="butter";
            json["translation"]=false;
            string changed=json.ToJsonString();
            File.WriteAllText(path,changed);
            w._preview.Begin(TimeSpan.FromSeconds(100));
            w.SyncLiveProfile(true);
            Check(w._theme=="pink" && w._forceLiveSync,"defer during seek");
            w.CancelPendingPosition();
            w.SyncLiveProfile(false);
            Check(w._theme=="butter" && !w._showTranslation && !AppSettings.UsageEnabled,"sync new settings");
            Check(w._boardPage!.HasMusic && w._page==0 && w.BoardPageCount()==2,"keep page by ID");
            Check(AppSettings.ReadLive()==LiveSync.Unchanged,"no rebuild when unchanged");
            File.WriteAllText(path,"{");
            w.SyncLiveProfile(true);
            Check(w._liveResult==LiveSync.Unreadable && w._theme=="butter","torn write leaves intact profile");
            File.Delete(path);
            w.SyncLiveProfile(true);
            Check(w._liveResult==LiveSync.Missing && !File.Exists(path),"never replace missing settings");
            File.WriteAllText(path,original);
            w._nextLiveSync=0;
            w.SyncLiveProfile(false);
            Check(w._theme=="pink" && w._boardPage!.HasMusic && w._page==1,"restore as soon as readable");
            Check(File.ReadAllText(path)==original,"no settings write on reload");
            w.CheckDraft(folder);
            Check(File.ReadAllText(path)==original,"editor is isolated");
            Console.WriteLine($"PASS {_checks} live simulator checks");
        }
        finally { w.Close(); }
    }
}
#endif
