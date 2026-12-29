using System.Diagnostics;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using ReverieWin.Services;
using static ReverieWin.Sk;

namespace ReverieWin;

// Isolated host for the same effect and signal decoder as MainWindow.
// The timer never sends a request to an AI service or writes a heartbeat.
internal sealed class PetGlowPreview : Window
{
    private static readonly (string Label,string Value)[] Models=PetGlowColors.Models;
    private readonly PetThinkingGlow _glow=new();
    private readonly DispatcherTimer _timer=new() { Interval=TimeSpan.FromMilliseconds(250) };
    private readonly Stopwatch _phase=Stopwatch.StartNew();
    private readonly Grid _screen=new() { Width=1920,Height=462,ClipToBounds=true };
    private readonly SkBuilder _ui=new(SettingsTheme.For("night"),()=>{});
    private readonly WrapPanel _controls=new();
    private readonly WrapPanel _palette=new() { Margin=new(0,5,0,1) };
    private bool _manual;
    private string _preference=PetGlowColors.Auto;
    private readonly TextBlock _state;
    private readonly Border _beacon=new() { Width=9,Height=9,CornerRadius=new(5),Margin=new(2,0,9,0) };
    private string _mode="live";
    private int _model;
    private string? _lastStatus;

    internal static Border ColorPicker(SkBuilder ui,string color,Action<string> pick,bool allowAuto=true)
    {
        var host=new Border();
        (string Label,string Value)[] options=allowAuto ? [(Tr("跟随 AI","Auto"),PetGlowColors.Auto),..Models] : Models;
        void Draw(string selected)
        {
            host.Child=ui.Segments(options,selected,
                id=>{ Draw(id);pick(id); },true,id=>
                {
                    if (id==PetGlowColors.Auto) return null;
                    var (a,b)=ProviderArt.Pet(!ui.T.Dark,id);
                    return ProviderArt.Brush(a,b,new(0,0),new(1,1));
                });
        }
        Draw(PetGlowColors.Clean(color));
        return host;
    }

    internal static void ShowFor(SettingsWindow owner)
    {
        foreach (Window w in owner.OwnedWindows)
            if (w is PetGlowPreview active)
            {
                if (active.WindowState==WindowState.Minimized) active.WindowState=WindowState.Normal;
                active.Activate();
                return;
            }
        var day=owner.DayDraft??AppSettings.Daily;
        var preview=new PetGlowPreview { Owner=owner,
            _preference=day.LightingColor, _manual=day.LightingMode=="manual" };
        preview.Show();
    }

    internal PetGlowPreview()
    {
        Title=Tr("Reverie   ·   桌宠思考光效","Reverie   ·   Pet glow");
        Icon=new BitmapImage(new Uri("pack://application:,,,/Resources/icon.png"));
        Background=Brush(Hex("1E1A2B"));
        var area=SystemParameters.WorkArea;
        Width=Math.Min(area.Width*.88,880);
        Height=Math.Min(area.Height*.85,Width*462/1920+181);
        MinWidth=Math.Min(536,Width);
        MinHeight=Math.Min(316,Height);
        WindowStartupLocation=WindowStartupLocation.Manual;
        Left=area.Left+(area.Width-Width)/2;
        Top=area.Top+(area.Height-Height)/2;
        var frame=new DockPanel { Margin=new(16,3,16,12) };
        var bar=new StackPanel();
        _state=_ui.Text("",13,560,Brush(Hex("E9E3F8")),true);
        var line=new DockPanel { Margin=new(0,9,0,6) };
        line.Children.Add(_beacon);
        line.Children.Add(_state);
        bar.Children.Add(line);
        bar.Children.Add(_controls);
        bar.Children.Add(_palette);
        DockPanel.SetDock(bar,Dock.Bottom);
        frame.Children.Add(bar);
        var photo=new Image { Source=new BitmapImage(new Uri("pack://application:,,,/Resources/PetGlowMoon.png")),
            Stretch=Stretch.Fill };
        RenderOptions.SetBitmapScalingMode(photo, BitmapScalingMode.HighQuality);
        _screen.Children.Add(photo);
        _screen.Children.Add(_glow);
        frame.Children.Add(new Viewbox { Stretch=Stretch.Uniform,Child=_screen });
        Content=frame;
        ThemedFrame.Attach(this)?.Refresh(_ui.T);
        KeyDown+=(_,e)=>{ if(e.Key==Key.Escape) Close(); };
        _timer.Tick+=(_,_)=>Tick();
        Loaded+=(_,_)=>{ _phase.Restart(); Controls(); Palette(); Tick(); _timer.Start(); };
        Closed+=(_,_)=>{ _timer.Stop(); _glow.Update(default,false,false); };
    }

    private void Controls()
    {
        _controls.Children.Clear();
        if (_manual) return;
        var options=_ui.Segments([(Tr("本机信号","Live signal"),"live"),(Tr("轮流演示","Cycle demo"),"auto"),
            (Tr("模拟思考","Simulate thinking"),"hold"),(Tr("模拟空闲","Simulate idle"),"idle")],_mode,
            m=>{ _mode=m; _phase.Restart(); Controls(); Tick(); },true);
        options.Margin=new(0,2,12,2);
        _controls.Children.Add(options);
        if (_mode is "auto" or "hold")
        {
            _controls.Children.Add(_ui.Button(Tr("切换 AI","Next AI"),()=>
            {
                _model=(_model+1)%Models.Length;
                _phase.Restart(); Tick();
            },height:28));
        }
    }

    private void Palette()
    {
        var title=_ui.Text(Tr("印象色","Glow color"),13,640);
        title.VerticalAlignment=VerticalAlignment.Center;
        title.Margin=new(0,0,10,0);
        _palette.Children.Add(title);
        _palette.Children.Add(ColorPicker(_ui,_preference,id=>
        {
            _preference=id;
            if (_mode=="auto") _phase.Restart();
            Tick();
        },!_manual));
        if (Owner is SettingsWindow settings)
        {
            var use=_ui.Button(Tr("带回设置","Use in settings"),()=>
            {
                var draft=settings.DayDraft??=AppSettings.Daily.Clean();
                draft.SetLightingColor(_preference);
                settings.DayResult=Tr("印象色已选，请保存日常设置。","Color selected. Save changes to apply.");
                Close();
                settings.RebuildAll();
            },height:28);
            use.Margin=new(12,0,0,0);
            _palette.Children.Add(use);
        }
    }

    private void Tick()
    {
        bool live=_mode=="live";
        if (!_manual && _mode=="auto" && _phase.Elapsed.TotalSeconds>=8)
        {
            _model=(_model+1)%Models.Length;
            _phase.Restart();
        }
        bool display=_mode=="hold" || (_mode=="auto" && _phase.Elapsed.TotalSeconds<6);
        var pet=_manual ? default : live ? PetPresence.Read(true) :
            PetPresence.Sample(display?"thinking":"idle",Models[_model].Value,DateTimeOffset.UtcNow);
        _glow.Update(pet,false,SystemParameters.ClientAreaAnimation,_preference,_manual);
        _screen.Opacity=pet.Sleeping?.77:1;
        string model=Models.FirstOrDefault(x=>x.Value==pet.Model).Label ?? Tr("通用","Default");
        string label=(live ? Tr("本机信号","Live signal") : Tr("模拟信号","Simulation"))+"   ·   "+
            (pet.Thinking ? model+Tr(" 正在思考"," thinking") :
             pet.Sleeping ? Tr("睡眠中","Sleeping") :
             live && !pet.Idle ? Tr("未收到桌宠状态，光效已熄灭","No pet signal · light off") : Tr("空闲","Idle"));
        if (_manual) label=Tr("手动常亮","Manual lighting");
        if (_preference!=PetGlowColors.Auto)
            label+="   ·   "+Tr("固定用色 ","Fixed color ")+Models.First(x=>x.Value==_preference).Label;
        if (_lastStatus==label) return;
        _lastStatus=label;
        _state.Text=label;
        _beacon.Background=Brush(pet.Thinking || _manual ?
            ProviderArt.Pet(false,PetGlowColors.Resolve(_preference,pet.Model)).C2 : Hex("998DA6"));
    }
}
