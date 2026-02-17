a = JSON.parse(Count1is0_result);
 
// if (e[0] != "actions") {// not sure if we need this or some version of it do we need to worry about not grabbing data that says actions?
//    Employeewebdetails = e[0]["_links"][1]["href"].replace("..", ""); //This is the next link for paging through records 5000 at a time.
 
var EmployeeObj;
 
try {
  EmployeeObj = JSON.parse(GetOver80_result);
} catch (error) {
  console.error('Error parsing GetOver80_result as JSON:', error);
}
 
if (Array.isArray(EmployeeObj)) {
  for (var i = 0; i <EmployeeObj.length; i++) {
    var item = EmployeeObj[i];
   
if (item._fields) {
  var Employee = item._fields.Employee; // "Employee ID"
  var Name = item._fields["PresentationNameSnapshot"]; // "Name"
  var Error = item._fields["CSUSY240SY240R3ErrorMessage"]; // "Error"
  var Dept = item._fields["PrimaryWorkAssignment.HROrganizationUnit.ShortDescription"];//?.replace(/,/g, ''); // "Dept"
  var Status = item._fields["RelationshipStatus"];//?.replace(/,/g, ''); // "Status" //READ THIS: the ?.replace(/,/g, ''); is removing all commas from the string with the (/,/g ) also the ? is a safety check to make sure the field is not null or undefined if it doesnt exist the expression returns undefined instaead of throwing an error.
  var Hours = item._fields["CSUSY240R3CompTimeTotalHours"]; // "Hours"
  var FTE = item._fields["PrimaryWorkAssignment.FTE"]; // "FTE"
  var PayrollRecurringTimeRecord = // Below I had to use payrolltime_state becasue going directly to the field i wanted just payrolltimerecord the data translate would not work 8/20/2025.
  (item._fields["PayrollRecurringTimeRecord_State"] && String(item._fields["PayrollRecurringTimeRecord_State"]).trim()) ||   // if returens a _state string we use it if not we return the fall back statement
  (Number(item._fields["PayrollRecurringTimeRecord"]) == 0 ? "No" :    // fallback here using payrollrecurringtimerecord instead of +_State column in the Buinsess Class
   Number(item._fields["PayrollRecurringTimeRecord"]) == 1 ? "Yes; All" :  //setting the fallback values
   Number(item._fields["PayrollRecurringTimeRecord"]) == 2 ? "2 returned error" : // currently we dont have any 2 but added an error catch if we ever get one.
   Number(item._fields["PayrollRecurringTimeRecord"]) == 3 ? "Yes; Eligibility Group Only" : "");//Not sure why I had to do it this way. Goes to a field _state that doesnt hold data that we want then defaults to the actual field and does the translation.
  // If the above code ever fails try a normal case or if statement or pull out the variable = payrollrecurringtimerecord_state use it without _state. Hopefully will work after that.
  var PayPeriodEndDate = item._fields["CSUSY240EmployeeToEmployeeTimerecordRel.PayPeriodDateRange.End"]; // "PayPeriodEndDate"
     
               
  Employeecsv += '\n' + Employee + ',"' + Name + '",' + Error + ',' + Dept + ',' + Status + ',' + Hours + ',' + FTE + ',' + PayrollRecurringTimeRecord + ',' + PayPeriodEndDate;
 
 
 
 
 
 
Count1is0_result = {"_count":0}