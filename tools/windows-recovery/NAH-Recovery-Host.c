#define WIN32_LEAN_AND_MEAN
#define UNICODE
#define _UNICODE
#include <windows.h>
#include "NAH-Recovery-Payload.h"

/* Signed standalone Win32 bootstrap. No arbitrary URLs or scripts are
   accepted from web content. The embedded PowerShell file is Authenticode
   signed separately before this EXE is built and signed. */
static void append(WCHAR *d, LPCWSTR s) { lstrcatW(d,s); }
static void fail(LPCWSTR msg,DWORD code){
    MessageBoxW(NULL,msg,L"NAH LabSuite - Khoi phuc cap nhat",MB_OK|MB_ICONERROR);
    ExitProcess(code);
}
void WINAPI wWinMainCRTStartup(void) {
    WCHAR local[2000],dir[2400],script[2600],shell[700],cmd[3600];
    DWORD n,got=0,exitCode=1;
    HANDLE f;
    STARTUPINFOW si;
    PROCESS_INFORMATION pi;
    n=GetEnvironmentVariableW(L"LOCALAPPDATA",local,2000);
    if(!n||n>=1999)fail(L"Khong tim thay thu muc nguoi dung.",2);
    lstrcpyW(dir,local);append(dir,L"\\NAH-LabSuite-Updates");
    CreateDirectoryW(dir,NULL);
    lstrcpyW(script,dir);append(script,L"\\NAH-Recovery-Runner.ps1");
    f=CreateFileW(script,GENERIC_WRITE,FILE_SHARE_READ,NULL,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,NULL);
    if(f==INVALID_HANDLE_VALUE)fail(L"Khong ghi duoc trinh khoi phuc.",3);
    if(!WriteFile(f,NAH_RECOVERY_PAYLOAD,(DWORD)NAH_RECOVERY_PAYLOAD_SIZE,&got,NULL)
      ||got!=(DWORD)NAH_RECOVERY_PAYLOAD_SIZE){
       CloseHandle(f);fail(L"Khong ghi du du lieu trinh khoi phuc.",4);
    }
    FlushFileBuffers(f);CloseHandle(f);
    n=GetSystemDirectoryW(shell,700);
    if(!n||n>=480)fail(L"Khong tim thay Windows PowerShell.",5);
    append(shell,L"\\WindowsPowerShell\\v1.0\\powershell.exe");
    lstrcpyW(cmd,L"\"");append(cmd,shell);
    append(cmd,L"\" -NoLogo -NoProfile -ExecutionPolicy Bypass -File \"");
    append(cmd,script);append(cmd,L"\"");
    ZeroMemory(&si,sizeof(si));si.cb=sizeof(si);
    ZeroMemory(&pi,sizeof(pi));
    if(!CreateProcessW(shell,cmd,NULL,NULL,FALSE,CREATE_NEW_CONSOLE,NULL,dir,&si,&pi))
        fail(L"Khong khoi chay duoc Windows PowerShell.",6);
    WaitForSingleObject(pi.hProcess,INFINITE);
    GetExitCodeProcess(pi.hProcess,&exitCode);
    CloseHandle(pi.hThread);CloseHandle(pi.hProcess);
    if(exitCode!=0)fail(L"Khoi phuc chua hoan tat. Xem recovery.log trong NAH-LabSuite-Updates.",exitCode);
    ExitProcess(0);
}