using System;
using System.Collections.Concurrent;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;

namespace VPhone {
    // All connect/read/write/wait/close operations belong to background threads.
    public sealed class WindowControl : IDisposable {
        public readonly ConcurrentQueue<string> Replies = new ConcurrentQueue<string>();
        sealed class Request { public string Line; public int Generation; }
        readonly ConcurrentQueue<Request> outgoing = new ConcurrentQueue<Request>();
        volatile int generation;
        readonly AutoResetEvent wake = new AutoResetEvent(false);
        readonly int port;
        volatile bool stopped, connected;
        public WindowControl(int port) {
            this.port = port;
            new Thread(Run) { IsBackground = true, Name = "vphone control" }.Start();
        }
        public bool Send(string line, int expectedGeneration) {
            if (!connected || stopped || generation != expectedGeneration || line.IndexOfAny(new char[] {'\r', '\n'}) >= 0) return false;
            outgoing.Enqueue(new Request { Line = line, Generation = expectedGeneration }); wake.Set(); return true;
        }
        public void Dispose() { if (stopped) return; stopped = true; wake.Set(); } // Never join on the UI thread.
        void Run() {
            while (!stopped) {
                using (var client = new TcpClient()) {
                    Thread reader = null;
                    try {
                        client.Connect(IPAddress.Loopback, port);
                        client.NoDelay = true;
                        var stream = client.GetStream(); stream.WriteTimeout = 1000;
                        generation++; connected = true; Replies.Enqueue("connected " + generation);
                        reader = new Thread(() => {
                            try {
                                // Bound incoming lines; decode UTF-8 only once a full line arrives.
                                var bytes = new System.Collections.Generic.List<byte>();
                                while (!stopped) {
                                    int b = stream.ReadByte();
                                    if (b < 0) break;
                                    if (b == 10) {
                                        Replies.Enqueue(Encoding.UTF8.GetString(bytes.ToArray()).TrimEnd('\r'));
                                        bytes.Clear();
                                    } else { bytes.Add((byte)b); if (bytes.Count > 65536) break; }
                                }
                            } catch { } finally { connected = false; wake.Set(); }
                        }) { IsBackground = true, Name = "vphone control reader" };
                        reader.Start();
                        while (!stopped && connected) {
                            Request request;
                            while (connected && outgoing.TryDequeue(out request)) {
                                if (request.Generation != generation) continue;
                                byte[] bytes = Encoding.UTF8.GetBytes(request.Line + "\n");
                                stream.Write(bytes, 0, bytes.Length);
                            }
                            wake.WaitOne(100);
                        }
                    } catch { } finally {
                        connected = false; client.Close();
                        if (reader != null) reader.Join();
                        Request ignored; while (outgoing.TryDequeue(out ignored)) { }
                        Replies.Enqueue("disconnected");
                    }
                }
                if (!stopped) wake.WaitOne(500);
            }
            wake.Dispose();
        }
    }
}
