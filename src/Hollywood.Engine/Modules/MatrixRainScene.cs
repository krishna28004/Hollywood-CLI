using Hollywood.Engine.Rendering;
using Hollywood.Engine.Simulation;

namespace Hollywood.Engine.Modules;

public sealed class MatrixRainScene
{
    private const string Glyphs = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ<>:+=*";
    private readonly Column[] columns = new Column[240];
    private double motionSeconds;

    private readonly record struct Column(int Offset, int Length, int Speed, int Gap, uint Seed);

    public MatrixRainScene(uint seed)
    {
        var random = new DeterministicRandom(seed);
        for (var x = 0; x < columns.Length; x++)
            columns[x] = new Column(random.Next(180), 6 + random.Next(21), 5 + random.Next(15),
                5 + random.Next(28), (uint)random.Next(int.MaxValue));
    }

    public void Update(TimeSpan elapsed, float activity)
    {
        motionSeconds += Math.Min(elapsed.TotalSeconds, 0.25) * (0.65 + 1.85 * activity);
    }

    public void Render(Canvas canvas)
    {
        for (var x = 0; x < canvas.Width; x++)
        {
            var column = columns[x];
            var step = (long)(motionSeconds * column.Speed) + column.Offset;
            var cycle = canvas.Height + column.Length + column.Gap;
            var head = (int)(step % cycle);
            var pass = (uint)(step / cycle);
            for (var tail = 0; tail < column.Length; tail++)
            {
                var y = head - tail;
                if ((uint)y >= (uint)canvas.Height) continue;
                // Keep the trail's glyphs stable as its head moves down the column.
                var value = unchecked((column.Seed ^ (uint)y * 0x9e3779b9u ^ pass * 0x85ebca6bu) * 0xc2b2ae35u);
                var glyph = Glyphs[(int)((value ^ (value >> 16)) % (uint)Glyphs.Length)];
                var style = tail == 0 ? (byte)7 : tail < column.Length / 3 ? (byte)2 : (byte)1;
                canvas.Set(x, y, glyph, style);
            }
        }
    }
}
