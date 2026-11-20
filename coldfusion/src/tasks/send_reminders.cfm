<!---
    Manual check for testing: runs the same reminder code as the scheduled task, right now.
    The scheduled task itself calls tasks/ReminderTask.cfc directly (no web request).
    Only the server itself (127.0.0.1) may open this page.
--->
<cfscript>
    if (!listFindNoCase("127.0.0.1,::1,0:0:0:0:0:0:0:1", cgi.remote_addr)) {
        cfheader(statusCode=403);
        writeOutput("Forbidden");
        abort;
    }

    writeOutput(new ReminderTask().sendDueReminders());
</cfscript>