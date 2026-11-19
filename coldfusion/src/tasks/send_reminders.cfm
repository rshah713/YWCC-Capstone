<!---
    Sends reminder emails. Run every minute by the scheduled task in Application.cfc.
      1. Medication reminders: emailed to the patient when the reminder time arrives.
      2. Meeting reminders: emailed to the doctor and the patient
         MEETING_REMINDER_MINUTES before a telehealth appointment starts.
    Each is emailed once (tracked with medication_reminder.sent_at and
    appointment.reminder_sent_at). Failed sends are logged to reminders.log.
--->
<cfscript>
    // Only the scheduled task on this same server may run this page
    if (!listFindNoCase("127.0.0.1,::1,0:0:0:0:0:0:0:1", cgi.remote_addr)) {
        cfheader(statusCode=403);
        writeOutput("Forbidden");
        abort;
    }

    // ---------- Settings ----------
    MEETING_REMINDER_MINUTES = 15;              // how long before a meeting to email
    EMAIL_TIME_ZONE = "America/New_York";       // times in emails are shown in Eastern Time
    // Base URL for links in emails. Set APP_BASE_URL in Infisical once the app is hosted
    // (e.g. https://medmanage.me); until then links point to the local server.
    appUrl = server.system.environment.APP_BASE_URL ?: ("http://127.0.0.1:" & cgi.server_port);

    dsn = application.datasourceName;
    mail = new components.Mail("reminders");

    // =====================================================================
    // 1. Medication reminders
    // =====================================================================

    // Reminders that are due and not yet emailed.
    // Only looks back 1 hour, so old reminders are never mass-emailed
    // (for example after the server was off for a while).
    due = queryExecute(
        "SELECT TOP (50) r.id,
                rx.name, rx.dosage_amount, rx.dosage_unit, rx.instructions,
                u.email, u.first_name
         FROM medication_reminder r
         JOIN prescription rx ON rx.prescription_id = r.prescription_id
         JOIN [user] u        ON u.user_id = r.patient_user_id
         WHERE r.sent_at IS NULL
           AND r.reminder_dtz <= SYSDATETIMEOFFSET()
           AND r.reminder_dtz >  DATEADD(hour, -1, SYSDATETIMEOFFSET())
         ORDER BY r.reminder_dtz",
        {},
        { datasource: dsn }
    );

    medicationSent = 0;

    for (i = 1; i <= due.recordCount; i++) {
        reminderId = due.id[i];

        // Claim the reminder first. If two servers run this at the same time,
        // only one of them gets recordCount = 1, so the patient gets one email.
        queryExecute(
            "UPDATE medication_reminder
             SET sent_at = SYSDATETIMEOFFSET()
             WHERE id = :id AND sent_at IS NULL",
            { id: { value: reminderId, cfsqltype: "cf_sql_bigint" } },
            { datasource: dsn, result: "claimResult" }
        );
        if (claimResult.recordCount != 1) {
            continue;
        }

        body = "<p>Hi " & encodeForHTML(due.first_name[i]) & ",</p>"
             & "<p>It's time to take <strong>" & encodeForHTML(due.name[i]) & "</strong> ("
             & encodeForHTML(due.dosage_amount[i] & " " & due.dosage_unit[i]) & ").</p>";
        if (len(trim(due.instructions[i]))) {
            body &= "<p>Instructions: " & encodeForHTML(due.instructions[i]) & "</p>";
        }
        body &= "<p>This is an automated reminder from MedManage.</p>";

        try {
            mail.send(
                subject = "Medication reminder: " & due.name[i],
                body    = body,
                toAddr  = due.email[i]
            );
            medicationSent++;
        } catch (any e) {
            // Sending failed: un-claim it so the next run tries again
            queryExecute(
                "UPDATE medication_reminder SET sent_at = NULL WHERE id = :id",
                { id: { value: reminderId, cfsqltype: "cf_sql_bigint" } },
                { datasource: dsn }
            );
            writeLog(file="reminders", type="error", text="Medication reminder #reminderId# failed: #e.message#");
        }
    }

    // =====================================================================
    // 2. Telehealth meeting reminders (doctor and patient)
    // =====================================================================

    // Meetings that start within the next MEETING_REMINDER_MINUTES and haven't been emailed.
    // Meetings that already started are skipped, so past meetings are never emailed.
    meetings = queryExecute(
        "SELECT TOP (50) a.appointment_id, a.meeting_title, a.start_dtz, a.end_dtz, a.jitsi_room_name,
                d.email AS doctor_email, d.first_name AS doctor_first_name, d.last_name AS doctor_last_name,
                p.email AS patient_email, p.first_name AS patient_first_name, p.last_name AS patient_last_name
         FROM [appointment] a
         JOIN [user] d ON d.user_id = a.doctor_user_id
         JOIN [user] p ON p.user_id = a.patient_user_id
         WHERE a.reminder_sent_at IS NULL
           AND a.start_dtz >  SYSDATETIMEOFFSET()
           AND a.start_dtz <= DATEADD(minute, :minutesBefore, SYSDATETIMEOFFSET())
         ORDER BY a.start_dtz",
        { minutesBefore: { value: MEETING_REMINDER_MINUTES, cfsqltype: "cf_sql_integer" } },
        { datasource: dsn }
    );

    meetingEmailsSent = 0;

    for (i = 1; i <= meetings.recordCount; i++) {
        apptId = meetings.appointment_id[i];

        // Claim the meeting so only one server emails it
        queryExecute(
            "UPDATE [appointment]
             SET reminder_sent_at = SYSDATETIMEOFFSET()
             WHERE appointment_id = :id AND reminder_sent_at IS NULL",
            { id: { value: apptId, cfsqltype: "cf_sql_bigint" } },
            { datasource: dsn, result: "claimResult" }
        );
        if (claimResult.recordCount != 1) {
            continue;
        }

        // Meeting details shared by both emails
        meetingDate = dateTimeFormat(meetings.start_dtz[i], "EEE, mmm d, yyyy", EMAIL_TIME_ZONE);
        meetingTime = dateTimeFormat(meetings.start_dtz[i], "h:nn tt", EMAIL_TIME_ZONE)
                    & " &ndash; " & dateTimeFormat(meetings.end_dtz[i], "h:nn tt", EMAIL_TIME_ZONE);
        joinLink = appUrl & "/meeting.cfm?jitsi_room_name=" & urlEncodedFormat(meetings.jitsi_room_name[i]);
        doctorName  = "Dr. " & meetings.doctor_first_name[i] & " " & meetings.doctor_last_name[i];
        patientName = meetings.patient_first_name[i] & " " & meetings.patient_last_name[i];

        recipients = [
            { email: meetings.doctor_email[i],  greeting: doctorName, withLine: "with your patient " & patientName },
            { email: meetings.patient_email[i], greeting: meetings.patient_first_name[i], withLine: "with " & doctorName }
        ];

        okCount = 0;
        for (r in recipients) {
            body = "<p>Hi " & encodeForHTML(r.greeting) & ",</p>"
                 & "<p>Your telehealth meeting <strong>" & encodeForHTML(meetings.meeting_title[i]) & "</strong> "
                 & encodeForHTML(r.withLine) & " starts in about " & MEETING_REMINDER_MINUTES & " minutes.</p>"
                 & "<p>Date: " & meetingDate & "<br>"
                 & "Time: " & meetingTime & " (Eastern Time)</p>"
                 & "<p><a href=""" & encodeForHTMLAttribute(joinLink) & """>Join the meeting</a> (sign in to MedManage first).</p>"
                 & "<p>This is an automated reminder from MedManage.</p>";

            try {
                mail.send(
                    subject = "Upcoming telehealth meeting: " & meetings.meeting_title[i],
                    body    = body,
                    toAddr  = r.email
                );
                okCount++;
                meetingEmailsSent++;
            } catch (any e) {
                writeLog(file="reminders", type="error", text="Meeting #apptId# reminder to #r.email# failed: #e.message#");
            }
        }

        // Both emails failed: un-claim so the next run tries again.
        // (If only one failed, it's logged; retrying would send the other person a duplicate.)
        if (okCount == 0) {
            queryExecute(
                "UPDATE [appointment] SET reminder_sent_at = NULL WHERE appointment_id = :id",
                { id: { value: apptId, cfsqltype: "cf_sql_bigint" } },
                { datasource: dsn }
            );
        }
    }

    writeOutput("Sent #medicationSent# medication reminder email(s) and #meetingEmailsSent# meeting reminder email(s).");
</cfscript>