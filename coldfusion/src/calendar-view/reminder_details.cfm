<!---
  Medication Reminder Details (shell) for patients, based on the
  "Medication Reminder Details" wireframe. Opened from the calendar with ?reminder_id=123.
  Only shows what the database has; no extra styling yet.
--->
<!--- Not logged in? auth_wall sends the user to the sign-in page and stops here --->
<cfinclude template="../templates/auth_wall.cfm">

<!--- Reminders belong to patients, so doctors never load one --->
<cfset isPatient = session.role EQ "patient">

<!--- Load the reminder only for a patient with a whole-number id. The query also checks it is theirs. --->
<cfparam name="url.reminder_id" default="">
<cfset found = false>
<cfif isPatient AND isValid("integer", url.reminder_id)>
    <cfset data = new calendar_data()>
    <cfset qReminder = data.getReminder(url.reminder_id, session.user_id)>
    <cfset found = qReminder.recordCount EQ 1>
</cfif>

<!--- Other upcoming reminders for the same prescription, and the month to go back to --->
<cfset backLink = "calendar.cfm">
<cfif found>
    <cfset qOthers = data.getOtherReminders(qReminder.prescription_id, session.user_id, qReminder.reminder_id)>
    <cfset backLink = "calendar.cfm?month=" & application.formatUserDateTime(qReminder.reminder_dtz, "yyyy-MM")>
</cfif>

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="../templates/sharedHTMLHead.cfm">
        <title>Medication Reminder Details</title>
    </head>

    <body>
        <cfinclude template="../templates/navbar.cfm">

        <cfoutput>
        <div class="page-read">
            <!--- Breadcrumb and back link --->
            <p class="crumb">Calendar / Telehealth / Reminder details</p>
            <p><a class="back-link" href="#backLink#">&larr; Back to calendar</a></p>

            <h1>Medication Reminder Details</h1>

            <!--- Doctor, bad id, or a reminder that isn't this patient's --->
            <cfif NOT isPatient>
                <p>Medication reminders are only for patients.</p>
            <cfelseif NOT found>
                <p>We couldn't find this reminder.</p>
            <cfelse>
                <p class="lede">See when you will be reminded and which prescription it belongs to.</p>

                <!--- The reminder: which medication, and when --->
                <section class="detail-section">
                    <h2>#encodeForHTML(qReminder.name & " " & chr(183) & " " & qReminder.dosage_amount & " " & qReminder.dosage_unit)#</h2>
                    <p class="muted">Medication reminder</p>
                    <dl>
                        <dt>Reminder date</dt>
                        <dd>#application.formatUserDateTime(qReminder.reminder_dtz, "EEE, mmm d, yyyy")#</dd>
                        <dt>Reminder time</dt>
                        <dd>#application.formatUserDateTime(qReminder.reminder_dtz, "h:nn tt")#</dd>
                    </dl>
                </section>

                <!--- The prescription this reminder belongs to --->
                <section class="detail-section">
                    <h2>Prescription</h2>
                    <p class="muted">Prescription ###qReminder.prescription_id#</p>
                    <dl>
                        <dt>Medication</dt>
                        <dd>#encodeForHTML(qReminder.name)#</dd>
                        <dt>Dosage</dt>
                        <dd>#encodeForHTML(qReminder.dosage_amount & " " & qReminder.dosage_unit)#</dd>
                        <dt>Total count</dt>
                        <dd>#encodeForHTML(qReminder.total_medication_count)#</dd>
                        <dt>Prescriber</dt>
                        <dd><cfif len(qReminder.doctor_last_name)>Dr. #encodeForHTML(qReminder.doctor_first_name & " " & qReminder.doctor_last_name)#</cfif></dd>
                        <dt>Start date</dt>
                        <dd>#dateFormat(qReminder.start_datetz, "mmm dd, yyyy")#</dd>
                        <dt>End date</dt>
                        <dd>#dateFormat(qReminder.end_datetz, "mmm dd, yyyy")#</dd>
                    </dl>
                    <h3>Instructions</h3>
                    <p>#encodeForHTML(qReminder.instructions)#</p>
                </section>

                <!--- Other upcoming reminders for this medication, each linking to its own details --->
                <section class="detail-section">
                    <h2>Other reminders for this medication</h2>
                    <cfif qOthers.recordCount EQ 0>
                        <p class="muted">No other upcoming reminders.</p>
                    </cfif>
                    <div class="other-list">
                        <cfloop query="qOthers">
                            <p>
                                <a href="reminder_details.cfm?reminder_id=#qOthers.reminder_id#">#application.formatUserDateTime(qOthers.reminder_dtz, "EEE, mmm d, yyyy")#</a>
                                <span class="muted">#application.formatUserDateTime(qOthers.reminder_dtz, "h:nn tt")#</span>
                            </p>
                        </cfloop>
                    </div>
                </section>
            </cfif>
        </div>
        </cfoutput>
    </body>
</html>
