using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using ReverieWin.Services;

namespace ReverieWin;

// Shared by the real display and the isolated preview. The compositor moves
// small frozen sprites, with no full-screen blur, frame timer or frame captures.
internal sealed class PetThinkingGlow : Decorator
{
    private readonly Canvas _stars=new() { IsHitTestVisible=false,ClipToBounds=true };
    private readonly List<ClockController> _trails=[];
    private (Color A, Color B) _colors;
    private bool _active, _motion;
    private int _transition;

    public PetThinkingGlow()
    {
        IsHitTestVisible = false;
        Focusable = false;
        Child = _stars;
        SizeChanged += (_,_)=>RefreshStars();
        Visibility = Visibility.Collapsed;
        IsVisibleChanged += (_, _) =>
        {
            if (!IsVisible) Stop();
            else if (_active) Breathe();
        };
    }

    internal void Update(PetPresence signal, bool light, bool motion, string preference=PetGlowColors.Auto, bool manual=false)
    {
        if (signal.Thinking || manual)
        {
            var colors = ProviderArt.Pet(light,PetGlowColors.Resolve(preference,signal.Model));
            if (_colors != colors)
            {
                _colors = colors;
                InvalidateVisual();
                if (_active && _motion==motion) RefreshStars();
            }
            if (_active && _motion == motion) return;
            _active = true;
            _motion = motion;
            if (Visibility == Visibility.Collapsed) Visibility = Visibility.Visible;
            else if (IsVisible) Breathe();
            return;
        }
        if (!_active)
        {
            if (!motion && Visibility == Visibility.Visible) Stop();
            return;
        }
        _active = false;
        if (!motion || !IsVisible) { Stop(); return; }
        int version = ++_transition;
        var fade = new DoubleAnimation(Opacity,0,TimeSpan.FromMilliseconds(460))
            { EasingFunction = new SineEase { EasingMode=EasingMode.EaseInOut } };
        fade.Completed += (_,_) => { if (version == _transition && !_active) Stop(); };
        BeginAnimation(OpacityProperty,fade);
    }

    private void Stop()
    {
        _transition++;
        ClearStars();
        BeginAnimation(OpacityProperty,null);
        if (!_active) Visibility = Visibility.Collapsed;
    }

    private void Breathe()
    {
        int version = ++_transition;
        RefreshStars();
        if (!_motion)
        {
            BeginAnimation(OpacityProperty,null);
            Opacity = .84;
            return;
        }
        var ease = new SineEase { EasingMode=EasingMode.EaseInOut };
        var rise = new DoubleAnimation(.03,1,TimeSpan.FromMilliseconds(410)) { EasingFunction=ease };
        rise.Completed += (_,_) =>
        {
            if (version != _transition || !_active || !IsVisible) return;
            BeginAnimation(OpacityProperty,new DoubleAnimation(1,.48,TimeSpan.FromSeconds(1.42))
                { EasingFunction=ease,AutoReverse=true,RepeatBehavior=RepeatBehavior.Forever });
        };
        BeginAnimation(OpacityProperty,rise);
    }

    private void ClearStars()
    {
        foreach (var trail in _trails) trail.Remove();
        _trails.Clear();
        _stars.Children.Clear();
    }

    private static DrawingBrush Spark(Color a,Color b,bool flare)
    {
        var drawing=new DrawingGroup();
        var haze=new RadialGradientBrush {
            GradientStops=new GradientStopCollection {
                new(Color.FromArgb(220,b.R,b.G,b.B),0),
                new(Color.FromArgb(88,b.R,b.G,b.B),.26),
                new(Color.FromArgb(0,a.R,a.G,a.B),1)
            }};
        var core=new SolidColorBrush(Color.FromRgb((byte)(192+b.R/4),(byte)(192+b.G/4),(byte)(192+b.B/4)));
        using (var dc=drawing.Open())
        {
            dc.DrawEllipse(haze,null,new(0,0),10,10);
            if (flare)
                dc.DrawGeometry(core,null,Geometry.Parse("M0,-10 Q.6,-1 7,0 Q.6,1 0,10 Q-.6,1 -7,0 Q-.6,-1 0,-10 Z"));
            else dc.DrawEllipse(core,null,new(0,0),2.55,2.55);
        }
        var brush=new DrawingBrush(drawing);
        brush.Freeze();
        return brush;
    }

    private void RefreshStars()
    {
        ClearStars();
        double w=ActualWidth,h=ActualHeight;
        if (!_active || !_motion || !IsVisible || w<10 || h<10) return;
        SpawnStars(w,h);
    }

    private void SpawnStars(double w,double h)
    {
        var random=new Random(916);
        var dot=Spark(_colors.A,_colors.B,false);
        var flare=Spark(_colors.A,_colors.B,true);
        int count=Math.Clamp((int)((w+h)/32),24,96);
        double perimeter=2*(w+h);
        for(int i=0;i<count;i++)
        {
            // Stratify the whole perimeter so the short ends also emit light.
            double u=((i+random.NextDouble())/count)*perimeter;
            Point start=u<w ? new(u,0) : u<w+h ? new(w,u-w) :
                u<2*w+h ? new(2*w+h-u,h) : new(0,perimeter-u);
            Vector toward=new Point(w*.5,h*.5)-start;
            double travel=.36+.39*random.NextDouble();
            var delta=toward*Math.Min(travel,Math.Min(w,h)*(.49+.38*random.NextDouble())/toward.Length);
            bool twinkle=i%7==0;
            double size=(twinkle?16:6)+(twinkle?11:8)*random.NextDouble();
            double seconds=2.2+random.NextDouble()*1.9;
            double phase=random.NextDouble();
            var sprite=new Border { Width=size,Height=size,Background=twinkle?flare:dot,
                Opacity=0,RenderTransformOrigin=new Point(.5,.5) };
            Canvas.SetLeft(sprite,start.X-size/2);
            Canvas.SetTop(sprite,start.Y-size/2);
            _stars.Children.Add(sprite);
            var clock=new ParallelTimeline(TimeSpan.Zero,TimeSpan.FromSeconds(seconds))
                { RepeatBehavior=RepeatBehavior.Forever };
            var transform=new TransformGroup();
            var move=new TranslateTransform();
            var shrink=new ScaleTransform();
            transform.Children.Add(shrink);
            transform.Children.Add(move);
            sprite.RenderTransform=transform;
            var duration=new Duration(TimeSpan.FromSeconds(seconds));
            var ease=new QuadraticEase { EasingMode=EasingMode.EaseOut };
            clock.Children.Add(new DoubleAnimation(0,delta.X,duration) { EasingFunction=ease });
            clock.Children.Add(new DoubleAnimation(0,delta.Y,duration) { EasingFunction=ease });
            clock.Children.Add(new DoubleAnimation(1.06,.36,duration));
            var opacity=new DoubleAnimationUsingKeyFrames { Duration=duration };
            double peak=twinkle?1:.56+random.NextDouble()*.43;
            foreach (var (at,value) in new[]{(0d,0d),(.11,peak*.8),(.22,peak),(.39,peak*.58),
                (.48,peak*(twinkle?.89:.52)),(.74,peak*.21),(.96,0d),(1d,0d)})
                opacity.KeyFrames.Add(new LinearDoubleKeyFrame(value,KeyTime.FromPercent(at)));
            clock.Children.Add(opacity);
            var group=clock.CreateClock();
            _trails.Add(group.Controller!);
            move.ApplyAnimationClock(TranslateTransform.XProperty,(AnimationClock)group.Children[0]);
            move.ApplyAnimationClock(TranslateTransform.YProperty,(AnimationClock)group.Children[1]);
            shrink.ApplyAnimationClock(ScaleTransform.ScaleXProperty,(AnimationClock)group.Children[2]);
            shrink.ApplyAnimationClock(ScaleTransform.ScaleYProperty,(AnimationClock)group.Children[2]);
            sprite.ApplyAnimationClock(OpacityProperty,(AnimationClock)group.Children[3]);
            group.Controller!.SeekAlignedToLastTick(TimeSpan.FromSeconds(seconds*phase),TimeSeekOrigin.BeginTime);
        }
    }

#if CALIBRATION
    // Sample the actual clocks on a detached visual. No desktop window is needed.
    internal void SampleTrails(double? phase)
    {
        if (_trails.Count==0) SpawnStars(ActualWidth,ActualHeight);
        if (!phase.HasValue) return;
        for (int i=0;i<_trails.Count;i++)
        {
            var controller=_trails[i];
            var duration=controller.Clock.Timeline.Duration.TimeSpan;
            controller.SeekAlignedToLastTick(duration*phase.Value,TimeSeekOrigin.BeginTime);
        }
    }
#endif

    protected override void OnRender(DrawingContext dc)
    {
        double w=ActualWidth, h=ActualHeight, shortest=Math.Min(w,h);
        if (shortest<=0) return;
        double d=Math.Min(shortest*.23,Math.Clamp(shortest*.135,24,90));
        var (a,b)=_colors;
        static Color WithAlpha(Color c,byte alpha) => Color.FromArgb(alpha,c.R,c.G,c.B);
        void Band(Rect area, Point start, Point end)
        {
            var brush=new LinearGradientBrush { StartPoint=start,EndPoint=end,
                GradientStops=new GradientStopCollection
                {
                    new(WithAlpha(b,242),0),new(WithAlpha(b,178),.046),
                    new(WithAlpha(a,117),.15),new(WithAlpha(a,54),.35),
                    new(WithAlpha(a,14),.67),new(WithAlpha(a,0),1)
                }};
            brush.Freeze();
            dc.DrawRectangle(brush,null,area);
        }
        Band(new(0,0,w,d),new(0,0),new(0,1));
        Band(new(0,h-d,w,d),new(0,1),new(0,0));
        Band(new(0,0,d,h),new(0,0),new(1,0));
        Band(new(w-d,0,d,h),new(1,0),new(0,0));
        // Soft glints along opposite edges. Tint the transparent stops too,
        // so that compositing over a light wallpaper doesn't leave gray seams.
        var sheen=new RadialGradientBrush
        {
            GradientStops=new GradientStopCollection
            {
                new(WithAlpha(b,151),0),new(WithAlpha(b,62),.32),
                new(WithAlpha(a,18),.68),new(WithAlpha(a,0),1)
            }
        };
        sheen.Freeze();
        dc.PushClip(new RectangleGeometry(new(0,0,w,h)));
        dc.DrawEllipse(sheen,null,new(.26*w,0),.34*w,d*.96);
        dc.DrawEllipse(sheen,null,new(.74*w,h),.34*w,d*.96);
        dc.DrawEllipse(sheen,null,new(0,.73*h),d*.88,.32*h);
        dc.DrawEllipse(sheen,null,new(w,.27*h),d*.88,.32*h);
        dc.Pop();
    }
}
