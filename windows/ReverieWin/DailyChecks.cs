#if CALIBRATION
using System.IO;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using ReverieWin.Services;
namespace ReverieWin;

public partial class SettingsWindow
{
    internal FrameworkElement DayScreen()
    {
        _pane=SettingsPane.Daily;
        RebuildAll();
        if(_order.Count!=6 || _order.Contains(SettingsPane.Account) || _order.Contains(SettingsPane.Quota))
            throw new InvalidOperationException("Account panes in everyday mode");
        return Card;
    }
}
public partial class MainWindow
{
    internal void CheckDaily(string folder)
    {
        Directory.CreateDirectory(folder);
        ApplyTheme();
        StudioPlacementChecks.Run();
        var report = SupportReport.Format(
            [new PanelMonitor("SECRET_DEVICE","SECRET_ID","SECRET_NAME",-1920,0,1920,462,120,120,false)],
            this,[new(DateTime.Now,SupportReport.Area.Display,unchecked((int)0x80070005))]);
        if (report.Contains("SECRET_") || !report.Contains("1920x462") || !report.Contains("125%") ||
            !report.Contains("0x80070005") || !report.Contains("Playing="))
            throw new InvalidOperationException("Support report fields");
        _ = SupportReport.Capture(this);
        _checks+=MachinePulse.Check()+PetPresence.Check();
        CheckGlow(folder);
        var plan=new AmbientPlan{ClockX=0};
        var clock=new AmbientClock(plan,BoardCanvas.FromScreen(1920,462),Colors.White);
        var home=clock.Bounds;
        clock.Avoid([home]);
        Check(!clock.Bounds.IntersectsWith(home) && plan.ClockX==0,"avoid without saving");
        clock.Avoid([]);
        Check(clock.Bounds==home,"return home");
        clock.Avoid([new Rect(0,0,4000,2000)]);
        Check(clock.Bounds==home,"no clear spot");
        Check(!new DayPlan().InspectPetLayer && new DayPlan{InspectPetLayer=true}.Clean().InspectPetLayer,"stage analysis is opt-in");
        var display=new WindowEvictor.WindowRect(343,1440,1920,462);
        Check(WindowEvictor.IsPetStage(display,display) &&
            !WindowEvictor.IsPetStage(new(390,1470,340,410),display),"full stage vs small window");
        // Exercise the same DIB reader for both a flat Electron matte and true alpha.
        var pixels=new int[1920*462];
        {
            var handle=System.Runtime.InteropServices.GCHandle.Alloc(pixels,System.Runtime.InteropServices.GCHandleType.Pinned);
            try
            {
                Rect[] Read()=>WindowEvictor.PetRegions(handle.AddrOfPinnedObject(),1920,462);
                void Fill(int x,int y,int w,int h,int ink=-1)
                {
                    for(int j=y;j<y+h;j++)Array.Fill(pixels,ink,j*1920+x,w);
                }
                Array.Fill(pixels,unchecked((int)0xff000000));
                Check(Read().Length==0,"empty opaque canvas");
                Fill(132,60,328,402);Fill(1480,100,306,362);Fill(950,414,38,38);
                var regions=Read();
                Check(regions.Length==2 && regions[0].Right<regions[1].Left,"two bodies leave centre clear and tiny props ignored");
                var screenClock=new AmbientClock(plan,BoardCanvas.Thumbnail(1920,462),Colors.White);
                var saved=screenClock.Bounds;
                screenClock.Avoid(regions);
                Check(Math.Abs(screenClock.Bounds.X-717.45)<1 && plan.ClockX==0,"clock clears both pets");
                Array.Clear(pixels);
                Fill(600,100,360,296,unchecked((int)0xcc998877));
                screenClock.Avoid(Read());
                Check(screenClock.Bounds!=saved,"return margin prevents edge jitter");
                Array.Clear(pixels);
                Fill(1348,80,357,382,unchecked((int)0xcc998877));
                screenClock.Avoid(Read());
                Check(screenClock.Bounds==saved && plan.ClockX==0,"return after passage on alpha stage");
            }
            finally{handle.Free();}
        }
        var timer=new FocusSession();
        Check(timer.Remaining(1,0).TotalSeconds==60 && !timer.Started,"timer initial");
        timer.Toggle(1,100);timer.Toggle(1,5100);
        Check(timer.Remaining(1,50000).TotalSeconds==55 && !timer.Running,"pause");
        timer.Toggle(1,60000);
        Check(timer.Remaining(1,120000)==TimeSpan.Zero && !timer.Running,"timer expired off-page");
        timer.Toggle(1,120001);Check(timer.Running,"restart");
        timer.Reset();Check(!timer.Started && !timer.Running,"reset");
        var day=new DayPlan{Night=true,Tasks=["", " first ", "second"],IdleMinutes=200,FocusMinutes=0,Photos=[@"\\share\test.png",@"C:\test.mp3"]}.Clean();
        Check(day.Photos.Length==0 && day.Tasks.SequenceEqual(["first","second"]) && day.FocusMinutes==1 && day.IdleMinutes==120,"sanitize");
        var noon=new DateTime(2026,5,1,12,0,0);
        Check(DayPlan.Holiday(noon)!="" && DayPlan.Holiday(noon.AddDays(1))=="","fixed dates");
        Check(ChooseScene(day,noon,false,true,false,false)==(AmbientPlan.Clock,0d,false),"away");
        Check(ChooseScene(day,noon.Date,true,false,false,false)==(DayPlan.Key,.28,false),"night");
        Check(ChooseScene(day,noon,true,false,true,true)==(null,.23,false),"playback");
        day.Quiet=true;
        Check(ChooseScene(day,noon,true,true,true,false)==(null,.48,true),"foreground quiet");
        var weather=DayWeather.Parse("City","""{"current":{"temperature_2m":1.5},"daily":{"temperature_2m_max":[2,3,4]}}""");
        Check(weather.Celsius==1.5 && weather.Highs.SequenceEqual([2d,3d,4d]),"forecast");
        bool invalid=false;
        try{DayWeather.Parse("City","""{"current":{"temperature_2m":123},"daily":{"temperature_2m_max":[2]}}""");}
        catch(InvalidDataException){invalid=true;}
        Check(invalid,"incomplete forecast");
        AppSettings.Ambient=new AmbientPlan{Enabled=true,IncludeUsage=false,Windowed=true,Order=[DayPlan.Key,AmbientPlan.Clock,AmbientPlan.Music]};
        Check(!AppSettings.UsageEnabled,"no accounts");
        Check(new DayPlan{Pets=true}.Clean().LightingMode=="off","do not reactivate old signal when accounts are disabled");
        var glowPlan=new DayPlan{PetGlowMode="manual",PetGlowColor="auto",Pets=true}.Clean();
        glowPlan.SetLightingColor("claude");
        Check(!glowPlan.Pets && glowPlan.LightingColor=="claude" && glowPlan.PetGlowColor=="auto","manual light without signal");
        glowPlan.PetGlowMode="auto";
        Check(glowPlan.Clean().Pets && glowPlan.LightingColor=="auto","restore automatic light preference");
        foreach(var profile in Enum.GetValues<BoardProfile>())
        {
            var grid=new BoardLayout{Grid=MagneticGrid.Standard(profile),Pages=[DayPlan.Page(profile)]};
            Check(grid.Valid(profile),"Today fits "+profile);
            var pages=new BoardSettings().DisplayLayout(profile).Pages;
            Check(pages.Count==3 && pages[0].Id==DayPlan.Key && !pages.Any(AmbientPlan.IsUsage),"everyday pages "+profile);
        }
        AppSettings.Daily=new DayPlan{Tasks=["PRIVATE"],Photos=[@"C:\PRIVATE.png"],App="PRIVATE",Event="PRIVATE",City="PRIVATE",PetGlowColor="claude"};
        var board=new BoardSettings();
        var layout=board.LayoutFor(BoardProfile.ultrawide);
        var widget=layout.Pages[0].Widgets[0];
        widget.Config.CustomTitle=widget.Config.PlanBadge="PRIVATE";
        widget.Config.CardTransparency=31;
        board.Save(layout,BoardProfile.ultrawide);
        AppSettings.BoardLayout=board.Code();
        var share=ThemePackage.Capture(true,true);
        var bytes=share.Encode();
        Check(!Encoding.UTF8.GetString(bytes).Contains("PRIVATE"),"shared theme privacy");
        Check(ThemePackage.Decode(bytes)!=null && share.Layout!=null,"portable theme");
        Check(BoardDocument.ParseShareCode(share.Layout!)!.LayoutFor(BoardProfile.ultrawide).Pages[0].Widgets[0].Config.CardTransparency==31,"keep design");
        Check(ThemePackage.Decode(Encoding.UTF8.GetBytes(Encoding.UTF8.GetString(bytes).Replace("\"version\": 1","\"version\": 4")))==null,"unknown version");
        Check(ThemePackage.Decode(Encoding.UTF8.GetBytes("{\"url\":\"test\","+Encoding.UTF8.GetString(bytes)[1..]))==null,"extraneous field");
        Check(ThemePackage.Decode(new byte[ThemePackage.Limit+1])==null,"size limit");
        AppSettings.TileTextPercent=110;AppSettings.CardRadius=48;AppSettings.CardShadowPercent=50;
        var undo=ThemePackage.Capture(true);
        Check(share.Commit() && AppSettings.CardRadius==32 && AppSettings.Daily.Event=="PRIVATE","apply");
        Check(undo.Commit(),"undo");
        AppSettings.CardRadius=4;
        AppSettings.Daily.PetGlowColor="auto";
        AppSettings.Load();
        Check(AppSettings.Daily.PetGlowColor=="claude","restore manual pet color from local settings");
        Check(AppSettings.TileTextPercent==110 && AppSettings.CardRadius==48 && AppSettings.CardShadowPercent==50 && AppSettings.Daily.Event=="PRIVATE" &&
              AppSettings.BoardLayout==undo.Layout && !AppSettings.UsageEnabled,"reload");
        var manual=new BoardSettings();
        var expanded=WindowsPages.DefaultLayout(BoardPreset.auto,BoardProfile.ultrawide);
        var custom=new BoardPage{Source="shared"};
        var card=BoardLayout.Widget(WidgetKind.tasks,0,0,3,2);
        card.Id+="-ffa2c1";
        custom.Widgets.Add(card);
        expanded.Pages.Add(custom);
        manual.Save(expanded,BoardProfile.ultrawide);
        AppSettings.BoardLayout=manual.Code();
        var full=ThemePackage.Capture(true,true);
        Check(ThemePackage.Decode(full.Encode())!=null && full.Layout!.Contains(card.Id),"custom page and manually added tile");
        card.Config.Provider="PRIVATE";
        AppSettings.BoardLayout=manual.Code();
        Check(ThemePackage.Decode(ThemePackage.Capture(true,true).Encode())==null,"unknown provider");
        AppSettings.BoardLayout=new BoardSettings{Preset="allInOne"}.Code();
        Check(ThemePackage.Decode(ThemePackage.Capture(true,true).Encode())!=null,"mixed preset");
        AppSettings.Daily=new DayPlan();
        AppSettings.Theme="pink"; AppSettings.GlowFinish="aurora";AppSettings.BoardLayout=null;
        AppSettings.Daily.AvoidPet=true;
        AppSettings.Daily.InspectPetLayer=true;
        _boardSettings=new BoardSettings();
        AppSettings.Ambient=new AmbientPlan{Enabled=true,Order=[AmbientPlan.Clock,AmbientPlan.Music]};
        SwitchPage(0);
        _watchPetUntil=Environment.TickCount64+120_000;
        SwitchPage(0);
        Check(_watchPetUntil>0 && _displayClock!=null,"same page relayout preserves pet clock preview");
        SwitchPage(1);
        Check(_watchPetUntil==0,"manual page change stops pet clock preview");
        foreach(string language in new[]{"zh","en"})
        {
            AppSettings.Language=language;
            var view=new SettingsWindow(this);
            var panel=view.DayScreen();
            void Choose(string name)
            {
                panel.Measure(new Size(1160,760));panel.Arrange(new Rect(0,0,1160,760));panel.UpdateLayout();
                var buttons=Descendants(panel).OfType<System.Windows.Controls.Button>().ToArray();
                var b=buttons.FirstOrDefault(button=>System.Windows.Automation.AutomationProperties.GetName(button)==name)
                    ?? throw new InvalidOperationException("Missing "+name+" in "+string.Join(",",
                        buttons.Select(button=>System.Windows.Automation.AutomationProperties.GetName(button))));
                b.RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Button.ClickEvent));
            }
            Choose(language=="zh"?"手动常亮":"Manual");
            Choose("Gemini");
            Check(view.DayDraft?.LightingColor=="gemini" && view.DayDraft.LightingMode=="manual","manual lighting without AI accounts");
            Choose(language=="zh"?"自动联动":"Auto");
            Check(view.DayDraft?.LightingMode=="auto" && view.DayDraft.LightingColor=="auto","automatic signal independent of color");
            panel.Measure(new Size(1160,760));panel.Arrange(new Rect(0,0,1160,760));panel.UpdateLayout();
            var img=new RenderTargetBitmap(1160,760,96,96,PixelFormats.Pbgra32);
            img.Render(panel);
            var enc=new PngBitmapEncoder();enc.Frames.Add(BitmapFrame.Create(img));
            using var file=File.Create(Path.Combine(folder,"daily-"+language+".png"));enc.Save(file);
            Check(file.Length>30000,"Daily settings "+language);
        }
        Console.WriteLine($"PASS {_checks} daily, scene and sharing checks");
    }

    private void CheckGlow(string folder)
    {
        var layer=new PetThinkingGlow();
        var now=DateTimeOffset.UtcNow;
        Check(new DayPlan().Clean().PetGlowColor=="auto" &&
            new DayPlan {PetGlowColor="other"}.Clean().PetGlowColor=="auto","old or invalid settings follow AI");
        foreach (var (_,model) in PetGlowColors.Models)
        {
            var pet=PetPresence.Sample("thinking",model,now);
            Check(pet.Thinking && PetGlowColors.Resolve("auto",pet.Model)==model,"auto "+model);
            foreach (var (_,choice) in PetGlowColors.Models)
                Check(PetGlowColors.Resolve(choice,pet.Model)==choice && pet.Model==model,"fixed color "+choice);
        }
        var chosen="auto";
        var picker=PetGlowPreview.ColorPicker(new SkBuilder(SettingsTheme.For("night"),()=>{}),chosen,x=>chosen=x);
        foreach (var id in new[]{"deepseek","gpt","gemini","claude","auto"})
        {
            int index=Array.FindIndex(PetGlowColors.Models,p=>p.Value==id)+1;
            var button=Descendants(picker).OfType<System.Windows.Controls.Button>().ElementAt(index);
            button.RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Button.ClickEvent));
            Check(chosen==id,"manual choice "+id);
        }
        Check(!layer.IsHitTestVisible && !layer.Focusable,"glow passes pointer input through");
        layer.Update(default,false,false,"gemini",true);
        Check(layer.Visibility==Visibility.Visible,"manual glow with no connected pet");
        layer.Update(default,false,false);
        Check(layer.Visibility==Visibility.Collapsed,"stop manual lighting when switching to waiting for signal");
        foreach (var (w,h) in new[]{(1920,462),(2304,528),(390,800),(512,512)})
        {
            var colors=new HashSet<uint>();
            foreach (string model in new[]{"deepseek","gpt","gemini","claude","unknown"})
            foreach (bool light in new[]{false,true})
            {
                var signal=PetPresence.Sample("thinking",model,now);
                layer.Update(signal,light,false);
                layer.Measure(new Size(w,h));layer.Arrange(new Rect(0,0,w,h));layer.UpdateLayout();
                var shot=new RenderTargetBitmap(w,h,96,96,PixelFormats.Pbgra32);
                shot.Render(layer);
                uint Pixel(int x,int y)
                {
                    var pixel=new uint[1];
                    shot.CopyPixels(new Int32Rect(x,y,1,1),pixel,4,0);
                    return pixel[0];
                }
                Check(signal.Thinking && layer.Visibility==Visibility.Visible && !layer.HasAnimatedProperties,
                    "reduced motion keeps a static glow");
                Check(Pixel(w/2,h/2)==0 && Pixel(w/2,1)>0 && Pixel(w/2,h-2)>0 &&
                    Pixel(1,h/2)>0 && Pixel(w-2,h/2)>0,"glow on four edges only");
                Check(colors.Add(Pixel(w/2,1)),"model and theme have distinct colors");
                if(model=="deepseek")
                {
                    var fixedSignal=PetPresence.Sample("thinking","claude",now);
                    layer.Update(fixedSignal,light,false,"deepseek");
                    var fixedImage=new RenderTargetBitmap(w,h,96,96,PixelFormats.Pbgra32);
                    fixedImage.Render(layer);
                    var pixel=new uint[1];
                    fixedImage.CopyPixels(new Int32Rect(w/2,1,1,1),pixel,4,0);
                    Check(pixel[0]==Pixel(w/2,1),"override uses chosen color during another AI's signal");
                }
            }
            layer.Update(PetPresence.Sample("sleeping","deepseek",now),false,false);
            Check(layer.Visibility==Visibility.Collapsed,"sleep clears glow");
            layer.Update(PetPresence.Sample("thinking","gpt",now),false,false);
            layer.Update(default,false,false);
            Check(layer.Visibility==Visibility.Collapsed,"idle or stale signal clears glow");
        }
        const int width=1920,height=462;
        var canvas=(System.Windows.Controls.Canvas)layer.Child;
        var scene=new System.Windows.Controls.Grid();
        scene.Children.Add(new System.Windows.Controls.Image {
            Source=new BitmapImage(new Uri("pack://application:,,,/Resources/PetGlowMoon.png")),
            Stretch=Stretch.Fill });
        scene.Children.Add(layer);
        void Layout()
        {
            scene.Measure(new Size(width,height));
            scene.Arrange(new Rect(0,0,width,height));
            scene.UpdateLayout();
        }
        layer.Update(PetPresence.Sample("thinking","gemini",now),false,true);
        Layout();
        layer.SampleTrails(null);
        Layout();
        var sprites=canvas.Children.Cast<FrameworkElement>().ToArray();
        Check(sprites.Length==74 && sprites.Count(v=>v.Opacity>.2)>18,"staggered visible sparkles");
        var image=new RenderTargetBitmap(width,height,96,96,PixelFormats.Pbgra32);
        image.Render(scene);
        var encoder=new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(image));
        using (var file=File.Create(Path.Combine(folder,"thinking.png"))) encoder.Save(file);
        double Distance(FrameworkElement v)
        {
            var p=v.TranslatePoint(new Point(v.Width/2,v.Height/2),canvas);
            return (p-new Point(width/2d,height/2d)).Length;
        }
        layer.SampleTrails(.22);
        var distances=sprites.Select(Distance).ToArray();
        Check(sprites.All(v=>v.Opacity>.5),"stars shine near edges");
        layer.SampleTrails(.98);
        Check(sprites.Select((v,i)=>Distance(v)<distances[i] && v.Opacity<.01).All(ok=>ok),
            "stars move inward and disappear");
        layer.Update(default,false,true);
        Check(canvas.Children.Count==0,"hidden glow releases all particles");
    }
}
#endif
