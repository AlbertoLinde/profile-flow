using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Web.Script.Serialization;

internal static class SwiftMatch {
    [DllImport("ProfileFlowCore.dll", CallingConvention = CallingConvention.Cdecl, ExactSpelling = true)]
    private static extern int pf_best_rule(byte[] bytes, int count);

    public static Rule Best(string url, IEnumerable<Rule> source) {
        Rule[] rows = source.ToArray();
        var request = new { url, rules = rows.Select(r => new { r.pattern, r.type, r.on }).ToArray() };
        var json = new JavaScriptSerializer { MaxJsonLength = Int32.MaxValue };
        byte[] bytes = Encoding.UTF8.GetBytes(json.Serialize(request));
        int index = pf_best_rule(bytes, bytes.Length);
        if (index == -1) return null;
        if (index < 0 || index >= rows.Length) throw new FormatException("Invalid Swift routing request.");
        return rows[index];
    }
}
