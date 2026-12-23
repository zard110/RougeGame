using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Reflection;
using System.Text;
using System.Threading;

[assembly: AssemblyTitle("缚风行 · 网页版")]
[assembly: AssemblyVersion("1.3.0.0")]

internal static class Launcher
{
    private static readonly string Root = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "site");
    private static readonly Dictionary<string, string> Routes = new Dictionary<string, string>(StringComparer.Ordinal);
    private static readonly Semaphore Slots = new Semaphore(12, 12);
    private static string address;

    private static int Main(string[] args)
    {
        int port = 18756;
        bool open = true;
        for (int i = 0; i < args.Length; ++i)
        {
            if (args[i] == "--no-browser") open = false;
            else if (args[i] != "--port" || ++i == args.Length || !Int32.TryParse(args[i], out port) || port < 0 || port > 65535)
            {
                Console.WriteLine("FufengXing.exe [--no-browser] [--port 0-65535]");
                return 2;
            }
        }
        var server = new TcpListener(IPAddress.Loopback, port);
        try
        {
            // The list is embedded at build time. Never resolve a client path on disk.
            using (var files = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("files")))
            {
                string path;
                while ((path = files.ReadLine()) != null)
                {
                    string diskPath = Path.Combine(Root, path.TrimStart('/').Replace('/', Path.DirectorySeparatorChar));
                    if (!File.Exists(diskPath)) throw new FileNotFoundException("缺少游戏文件，请完整解压后启动。" + path);
                    Routes.Add(path, diskPath);
                }
            }
            server.ExclusiveAddressUse = true;
            server.Start();
            address = "127.0.0.1:" + ((IPEndPoint)server.LocalEndpoint).Port;
            string url = "http://" + address + "/";
            Console.WriteLine("缚风行 · 网页版  1.3.0");
            Console.WriteLine(url);
            Console.WriteLine("游玩期间请保留此窗口。关闭窗口或按 Ctrl+C 即可结束服务。");
            if (open)
            {
                try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); }
                catch (System.ComponentModel.Win32Exception) { Console.WriteLine("请复制上面的网址到浏览器打开。"); }
            }
            while (true)
            {
                TcpClient client = server.AcceptTcpClient();
                if (!Slots.WaitOne(0)) { client.Close(); continue; }
                ThreadPool.QueueUserWorkItem(Serve, client);
            }
        }
        catch (SocketException error)
        {
            Console.Error.WriteLine("无法启动本机服务。请检查端口 {0} 是否已被占用。", port);
            Console.Error.WriteLine(error.Message);
        }
        catch (Exception error) { Console.Error.WriteLine(error.Message); }
        finally { server.Stop(); }
        if (open && !Console.IsInputRedirected) { Console.WriteLine("按回车退出。"); Console.ReadLine(); }
        return 1;
    }

    private static string Mime(string name)
    {
        switch (Path.GetExtension(name))
        {
            case ".html": return "text/html; charset=utf-8";
            case ".css": return "text/css; charset=utf-8";
            case ".js": return "text/javascript; charset=utf-8";
            case ".wasm": return "application/wasm";
            case ".png": return "image/png";
            case ".webp": return "image/webp";
            case ".woff2": return "font/woff2";
            case ".txt": return "text/plain; charset=utf-8";
            default: return "application/octet-stream";
        }
    }

    private static void Headers(Stream stream, string status, string mime = "text/plain", long length = 0)
    {
        byte[] data = Encoding.ASCII.GetBytes("HTTP/1.1 " + status + "\r\nContent-Type: " + mime +
            "\r\nContent-Length: " + length + "\r\nX-Content-Type-Options: nosniff" +
            "\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n");
        stream.Write(data, 0, data.Length);
    }

    private static void Serve(object state)
    {
        using (var client = (TcpClient)state)
        try
        {
            client.ReceiveTimeout = 5000;
            client.SendTimeout = 20000;
            NetworkStream stream = client.GetStream();
            byte[] data = new byte[16384];
            int count = 0;
            string headers;
            do
            {
                int read = stream.Read(data, count, data.Length - count);
                if (read <= 0) return;
                count += read;
                headers = Encoding.ASCII.GetString(data, 0, count);
            } while (!headers.Contains("\r\n\r\n"));
            string[] lines = headers.Split(new[] { "\r\n" }, StringSplitOptions.None);
            string[] request = lines[0].Split(' ');
            if (request.Length != 3 || (request[0] != "GET" && request[0] != "HEAD"))
            {
                Headers(stream, "405 Method Not Allowed");
                return;
            }
            string host = null;
            for (int i = 1; i < lines.Length && lines[i].Length > 0; ++i)
            {
                if (lines[i].StartsWith("Host:", StringComparison.OrdinalIgnoreCase))
                    host = lines[i].Substring(5).Trim();
            }
            if (host != address && !(address == "127.0.0.1:80" && host == "127.0.0.1"))
            {
                Headers(stream, "403 Forbidden");
                return;
            }
            string path = request[1].Split('?')[0];
            string file;
            if (!Routes.TryGetValue(path == "/" ? "/index.html" : path, out file))
            {
                Headers(stream, "404 Not Found");
                return;
            }
            using (var source = File.OpenRead(file))
            {
                Headers(stream, "200 OK", Mime(file), source.Length);
                if (request[0] == "GET") source.CopyTo(stream);
            }
        }
        catch (IOException) { /* The browser may cancel a request during navigation. */ }
        catch (SocketException) { }
        catch (UnauthorizedAccessException) { }
        finally { Slots.Release(); }
    }
}
