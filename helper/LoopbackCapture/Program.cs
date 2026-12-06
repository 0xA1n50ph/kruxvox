// Captura o que está tocando na saída padrão do Windows (WASAPI loopback) e envia para o
// visualizador como float32 estéreo via UDP em 127.0.0.1.
//
// Uso: LoopbackCapture <porta> [pid_do_processo_pai]
// Pacote: "LBK1" (4 bytes) | int32 sample rate | float32 L,R intercalados (até 1024 frames)
//
// Encerra sozinho quando o processo pai (Godot) fecha. Reinicia a captura quando o
// dispositivo de saída padrão muda (ex.: trocar caixas de som por fone).

using System.Diagnostics;
using System.Net.Sockets;
using System.Text;
using NAudio.CoreAudioApi;
using NAudio.CoreAudioApi.Interfaces;
using NAudio.Wave;

// Argumentos inválidos encerram com código 2 em vez de uma exceção não tratada.
int port = 47321, parentPid = -1;
if (args.Length > 0 && (!int.TryParse(args[0], out port) || port is < 1 or > 65535))
{
    Console.Error.WriteLine($"porta inválida: {args[0]}");
    return 2;
}
if (args.Length > 1 && !int.TryParse(args[1], out parentPid))
{
    Console.Error.WriteLine($"pid inválido: {args[1]}");
    return 2;
}

Process? parent = null;
if (parentPid > 0)
{
    try { parent = Process.GetProcessById(parentPid); }
    catch (ArgumentException) { return 1; }
}

using var udp = new UdpClient();
udp.Connect("127.0.0.1", port);

using var enumerator = new MMDeviceEnumerator();
var notifier = new DefaultDeviceNotifier();
enumerator.RegisterEndpointNotificationCallback(notifier);

CaptureSession? session = null;
while (parent == null || !parent.HasExited)
{
    if (session == null || session.Failed || notifier.RestartRequested)
    {
        notifier.RestartRequested = false;
        session?.Dispose();
        session = CaptureSession.TryStart(udp);
    }
    Thread.Sleep(session == null ? 1000 : 250);
}

session?.Dispose();
enumerator.UnregisterEndpointNotificationCallback(notifier);
return 0;


sealed class CaptureSession : IDisposable
{
    readonly WasapiCapture capture;
    volatile bool stopping;
    public volatile bool Failed;

    CaptureSession(WasapiCapture capture, UdpClient udp)
    {
        this.capture = capture;
        var sender = new PacketSender(udp, capture.WaveFormat);
        capture.DataAvailable += (_, e) => sender.Send(e.Buffer, e.BytesRecorded);
        capture.RecordingStopped += (_, _) => { if (!stopping) Failed = true; };
    }

    public static CaptureSession? TryStart(UdpClient udp)
    {
        try
        {
            var session = new CaptureSession(new LowLatencyLoopback(), udp);
            session.capture.StartRecording();
            Console.WriteLine($"Capturando: {session.capture.WaveFormat}");
            return session;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine($"Falha ao iniciar captura: {ex.Message}");
            return null;
        }
    }

    public void Dispose()
    {
        stopping = true;
        try { capture.StopRecording(); } catch { }
        capture.Dispose();
    }
}


// WasapiLoopbackCapture usa buffer de 100 ms e entrega blocos a cada ~50 ms, o que
// atrasa os visuais. Aqui: buffer de 20 ms (blocos a cada ~10 ms).
sealed class LowLatencyLoopback : WasapiCapture
{
    const int BufferMs = 20;

    public LowLatencyLoopback()
        : base(WasapiLoopbackCapture.GetDefaultLoopbackCaptureDevice(), false, BufferMs) { }

    protected override AudioClientStreamFlags GetAudioClientStreamFlags()
        => AudioClientStreamFlags.Loopback | base.GetAudioClientStreamFlags();
}


sealed class PacketSender
{
    const int MaxFrames = 1024;
    static readonly Guid FloatSubFormat = new("00000003-0000-0010-8000-00aa00389b71");

    readonly UdpClient udp;
    readonly bool isFloat;
    readonly int bytesPerSample;
    readonly int channels;
    readonly byte[] packet = new byte[8 + MaxFrames * 8];

    public PacketSender(UdpClient udp, WaveFormat format)
    {
        this.udp = udp;
        bytesPerSample = format.BitsPerSample / 8;
        channels = format.Channels;
        isFloat = format.Encoding == WaveFormatEncoding.IeeeFloat
            || (format is WaveFormatExtensible ext && ext.SubFormat == FloatSubFormat);
        Encoding.ASCII.GetBytes("LBK1").CopyTo(packet, 0);
        BitConverter.TryWriteBytes(packet.AsSpan(4), format.SampleRate);
    }

    public void Send(byte[] buffer, int bytes)
    {
        int frameBytes = bytesPerSample * channels;
        if (frameBytes == 0) return;
        int frames = bytes / frameBytes;
        int pos = 0;
        while (frames > 0)
        {
            int n = Math.Min(frames, MaxFrames);
            int o = 8;
            for (int i = 0; i < n; i++)
            {
                float l = Read(buffer, pos);
                float r = channels > 1 ? Read(buffer, pos + bytesPerSample) : l;
                BitConverter.TryWriteBytes(packet.AsSpan(o), l);
                BitConverter.TryWriteBytes(packet.AsSpan(o + 4), r);
                o += 8;
                pos += frameBytes;
            }
            // Sem ninguém escutando a porta o Windows pode lançar ConnectionReset; ignorar.
            try { udp.Send(packet, o); } catch (SocketException) { }
            frames -= n;
        }
    }

    float Read(byte[] b, int i)
    {
        if (isFloat) return BitConverter.ToSingle(b, i);
        return bytesPerSample switch
        {
            2 => BitConverter.ToInt16(b, i) / 32768f,
            3 => ((b[i] | b[i + 1] << 8 | b[i + 2] << 16) << 8 >> 8) / 8388608f,
            4 => BitConverter.ToInt32(b, i) / 2147483648f,
            _ => 0f,
        };
    }
}


sealed class DefaultDeviceNotifier : IMMNotificationClient
{
    public volatile bool RestartRequested;

    public void OnDefaultDeviceChanged(DataFlow flow, Role role, string defaultDeviceId)
    {
        if (flow == DataFlow.Render && role == Role.Multimedia) RestartRequested = true;
    }

    public void OnDeviceStateChanged(string deviceId, DeviceState newState) { }
    public void OnDeviceAdded(string pwstrDeviceId) { }
    public void OnDeviceRemoved(string deviceId) { }
    public void OnPropertyValueChanged(string pwstrDeviceId, PropertyKey key) { }
}
