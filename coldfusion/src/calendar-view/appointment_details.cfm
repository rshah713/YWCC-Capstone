<!---
  Appointment Details (shell) for doctors and patients, based on the
  "Appointment Details · Doctor" and "Appointment Details · Patient" wireframes.
  Opened from the calendar with ?appointment_id=123.
  Only shows what the database has; no extra styling yet.
--->
<!--- Not logged in? auth_wall sends the user to the sign-in page and stops here --->
<cfinclude template="../templates/auth_wall.cfm">

<cfset role = session.role>
<cfset isPatient = role EQ "patient">

<!--- Load the appointment only if the id is a whole number. The query also checks it belongs to this user. --->
<cfparam name="url.appointment_id" default="">
<cfif isValid("integer", url.appointment_id)>
    <cfset qAppt = new calendar_data().getAppointment(url.appointment_id, role, session.user_id)>
    <cfset found = qAppt.recordCount EQ 1>
<cfelse>
    <cfset found = false>
</cfif>

<!--- The meeting is over once its end time has passed --->
<cfset isOver = found AND dateCompare(qAppt.end_dtz, now()) LTE 0>

<!--- "Back to calendar" opens the calendar on the appointment's month --->
<cfset backLink = "calendar.cfm">
<cfif found>
    <cfset backLink = "calendar.cfm?month=" & application.formatUserDateTime(qAppt.start_dtz, "yyyy-MM")>
</cfif>

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="../templates/sharedHTMLHead.cfm">
        <title>Appointment Details</title>
    </head>

    <body>
        <cfinclude template="../templates/navbar.cfm">

        <cfoutput>
        <div class="page-read">
            <!--- Breadcrumb and back link --->
            <p class="crumb">Calendar / Telehealth / Appointment details</p>
            <p><a class="back-link" href="#backLink#">&larr; Back to calendar</a></p>

            <h1>Appointment Details</h1>

            <!--- Bad id, or the appointment isn't this user's --->
            <cfif NOT found>
                <p>We couldn't find this appointment.</p>
            <cfelse>
                <!--- Say "past" for meetings that already ended --->
                <p class="lede"><cfif isPatient>See the details of your <cfif isOver>past<cfelse>upcoming</cfif> visit.<cfelseif isOver>Review this past appointment.<cfelse>Review this appointment before your visit.</cfif></p>

                <!--- The appointment itself --->
                <section class="detail-section">
                    <h2>#encodeForHTML(qAppt.meeting_title)#</h2>
                    <p class="muted">Appointment ###qAppt.appointment_id#</p>
                    <p class="detail-actions">
                        <!--- Only offer Join while the meeting hasn't ended --->
                        <cfif NOT isOver>
                            <a class="button-link" href="../meeting.cfm?jitsi_room_name=#urlEncodedFormat(qAppt.jitsi_room_name)#">Join Meeting</a>
                        <cfelse>
                            <span class="muted">This meeting has ended.</span>
                        </cfif>
                    </p>
                    <dl>
                        <dt>Date</dt>
                        <dd>#application.formatUserDateTime(qAppt.start_dtz, "EEE, mmm d, yyyy")#</dd>
                        <dt>Time</dt>
                        <dd>#application.formatUserDateTime(qAppt.start_dtz, "h:nn tt")#&ndash;#application.formatUserDateTime(qAppt.end_dtz, "h:nn tt")#</dd>
                        <dt><cfif isPatient>Doctor<cfelse>Patient</cfif></dt>
                        <dd><cfif isPatient>Dr. </cfif>#encodeForHTML(qAppt.other_first_name & " " & qAppt.other_last_name)#</dd>
                        <dt>Recording consent</dt>
                        <dd>#yesNoFormat(val(qAppt.has_patient_recording_consent))#</dd>
                    </dl>
                </section>

                <!--- Meeting summary, if one has been written yet --->
                <section class="detail-section">
                    <h2>Meeting summary</h2>
                    <cfif len(qAppt.meeting_summary)>
                        <p>#encodeForHTML(qAppt.meeting_summary)#</p>
                    <cfelse>
                        <p class="muted">Not available yet. A summary is added to this appointment after the meeting ends.</p>
                    </cfif>
                </section>

                <!--- The other person: doctors see the patient's info, patients see their doctor --->
                <section class="detail-section">
                    <cfif isPatient>
                        <h2>Your doctor</h2>
                        <dl>
                            <dt>Name</dt>
                            <dd>Dr. #encodeForHTML(qAppt.other_first_name & " " & qAppt.other_last_name)#</dd>
                            <dt>Email</dt>
                            <dd>#encodeForHTML(qAppt.other_email)#</dd>
                        </dl>
                    <cfelse>
                        <h2>Patient</h2>
                        <p class="muted">User ###qAppt.other_user_id#</p>
                        <dl>
                            <dt>Name</dt>
                            <dd>#encodeForHTML(qAppt.other_first_name & " " & qAppt.other_last_name)#</dd>
                            <dt>Date of birth</dt>
                            <dd>#dateFormat(qAppt.other_date_of_birth, "mmm d, yyyy")#</dd>
                            <dt>Email</dt>
                            <dd>#encodeForHTML(qAppt.other_email)#</dd>
                            <dt>Gender</dt>
                            <dd>#encodeForHTML(qAppt.other_gender)#</dd>
                        </dl>
                    </cfif>
                </section>

                <!--- Meeting room name from the appointment --->
                <section class="detail-section">
                    <h2>Telehealth visit</h2>
                    <dl>
                        <dt>Meeting room</dt>
                        <dd>#encodeForHTML(qAppt.jitsi_room_name)#</dd>
                    </dl>
                </section>
            </cfif>
        </div>
        </cfoutput>
    </body>
</html>
