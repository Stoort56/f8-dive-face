using Toybox.WatchUi;
using Toybox.Graphics;

// Pure-black background drawable. Watchface base layer.
class DiveFaceBackground extends WatchUi.Drawable {

    function initialize() {
        var dictionary = {
            :identifier => "DiveFaceBackground"
        };
        Drawable.initialize(dictionary);
    }

    function draw(dc) {
        dc.setColor(Graphics.COLOR_TRANSPARENT, 0x000000);
        dc.clear();
    }
}
