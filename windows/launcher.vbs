Set fso = CreateObject("Scripting.FileSystemObject")
Set shell = CreateObject("WScript.Shell")

scriptDir = fso.GetParentFolderName(WScript.ScriptFullName)
psScript = fso.BuildPath(scriptDir, "ytdlp-handler.ps1")

uriArg = ""
If WScript.Arguments.Count > 0 Then
    uriArg = WScript.Arguments(0)
End If

uriArg = Replace(uriArg, """", "")
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & psScript & """ -RawUri """ & uriArg & """"
shell.Run cmd, 0, False
